import 'design_foundation.dart';
import '../services/financial_account_picker.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'school_shell.dart';
import 'school_theme.dart';
import 'school_records.dart';
import 'school_finance.dart';
import 'student_fee_ledger.dart';
import 'fee_ledger_screen.dart';
import 'monthly_billing_screen.dart';
import 'fee_concession_dialog.dart';
import 'recurring_concessions_screen.dart';

class FeesScreen extends StatefulWidget {
  const FeesScreen({super.key});

  @override
  State<FeesScreen> createState() => _FeesScreenState();
}

class _FeeView {
  const _FeeView(this.student, this.invoice, this.prior);

  final int prior;
  int get total => balance + prior;

  final SchoolStudent student;
  final SchoolInvoice? invoice;

  int get billed => invoice?.amountDue ?? 0;
  int get paid => invoice?.paid ?? 0;
  int get balance => invoice?.balance ?? 0;

  bool get isBilled => invoice != null;
  bool get isPaid => invoice != null && invoice!.isPaid;
}

class _FeesScreenState extends State<FeesScreen> {
  final _searchController = TextEditingController();

  final DateTime _currentMonth = DateTime.now().toUtc().add(
    const Duration(hours: 5),
  );

  String _filter = 'All';
  bool _saving = false;

  late final String _month = SchoolFinance.monthKey(_currentMonth);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<int?> _askAmount({
    required String title,
    required String studentName,
    required String label,
    int? maximum,
  }) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 380,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    studentName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (maximum != null) ...[
                    const SizedBox(height: 7),
                    Text('Outstanding: ${SchoolFinance.pkr(maximum)}'),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: label,
                      prefixText: 'Rs. ',
                    ),
                    validator: (value) {
                      final amount = int.tryParse(value?.trim() ?? '');

                      if (amount == null || amount <= 0) {
                        return 'Enter a valid positive amount';
                      }

                      if (maximum != null && amount > maximum) {
                        return 'Cannot exceed outstanding balance';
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
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) {
                  return;
                }

                Navigator.pop(dialogContext, int.parse(controller.text.trim()));
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    // Let the dialog finish its closing animation.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();

    return amount;
  }

  late final Future<bool> _canManageFees = SchoolFinance.canManageFees();

  Future<void> _editMonthlyFee(_FeeView record) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final current = SchoolFinance.monthKey(now);
      final next = SchoolFinance.monthKey(DateTime(now.year, now.month + 1));
      final currentFee = await SchoolFinance.monthlyFee(
        record.student.id,
        current,
      );
      final nextFee = await SchoolFinance.monthlyFee(record.student.id, next);
      if (!mounted) return;
      final form = GlobalKey<FormState>();
      String effective = current;
      String amount = currentFee?.toString() ?? '';
      final result = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, change) => AlertDialog(
            title: Text('Manage fee — ${record.student.name}'),
            content: SizedBox(
              width: 390,
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      currentFee == null
                          ? 'Current month: class fee / not configured'
                          : 'Current month: ${SchoolFinance.pkr(currentFee)}',
                    ),
                    Text(
                      nextFee == null
                          ? 'Next month: class fee / not configured'
                          : 'Next month: ${SchoolFinance.pkr(nextFee)}',
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: effective,
                      decoration: const InputDecoration(
                        labelText: 'Effective month',
                      ),
                      items: [
                        DropdownMenuItem(
                          value: current,
                          child: const Text('This month'),
                        ),
                        DropdownMenuItem(
                          value: next,
                          child: const Text('Next month'),
                        ),
                      ],
                      onChanged: (v) => change(() => effective = v ?? current),
                    ),
                    TextFormField(
                      initialValue: amount,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'New monthly fee (PKR)',
                        prefixText: 'Rs. ',
                      ),
                      onChanged: (v) => amount = v,
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null || n < 0 || n > 100000000
                            ? 'Enter a valid whole-rupee fee'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Applies to invoices not yet generated. Existing invoices and payment history are unchanged.',
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(dialogContext, {
                      'month': effective,
                      'amount': amount,
                    });
                  }
                },
                child: const Text('Save fee'),
              ),
            ],
          ),
        ),
      );
      if (result != null && mounted) {
        await SchoolFinance.setMonthlyFee(
          record.student.id,
          int.parse(result['amount']!),
          result['month']!,
        );
        _message(
          'Individual monthly fee updated. Existing invoices unchanged.',
        );
      }
    } catch (error) {
      _message('Unable to manage fee: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _adjustInvoice(_FeeView record) async {
    if (_saving || record.invoice == null) return;
    setState(() => _saving = true);
    try {
      final history = await SchoolFinance.adjustments(record.invoice!.id);
      if (!mounted) return;
      final form = GlobalKey<FormState>();
      const categories = [
        'Admission charge',
        'Additional charge',
        'Late fine',
        'Discount',
        'Correction increase',
        'Correction decrease',
      ];
      String category = categories.first, amount = '', reason = '';
      final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, change) => AlertDialog(
            title: Text('Adjust invoice — ${record.student.name}'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Billed: ${SchoolFinance.pkr(record.billed)} · Paid: ${SchoolFinance.pkr(record.paid)}',
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Adjustment type',
                        ),
                        items: categories
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                        onChanged: (v) =>
                            change(() => category = v ?? categories.first),
                      ),
                      TextFormField(
                        key: const ValueKey('adjustAmount'),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Amount (PKR)',
                          prefixText: 'Rs. ',
                        ),
                        onChanged: (v) => amount = v,
                        validator: (v) {
                          final n = int.tryParse(v ?? '');
                          if (n == null || n <= 0 || n > 100000000) {
                            return 'Enter a positive whole-rupee amount';
                          }
                          if ((category == 'Discount' ||
                                  category == 'Correction decrease') &&
                              n > record.balance) {
                            return 'Cannot reduce below paid amount';
                          }
                          return null;
                        },
                      ),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Reason (required)',
                        ),
                        maxLength: 500,
                        onChanged: (v) => reason = v.trim(),
                        validator: (v) =>
                            (v ?? '').trim().isEmpty ? 'Enter a reason' : null,
                      ),
                      const Text(
                        'Changes this invoice only. Monthly fee rates and payment history remain unchanged.',
                      ),
                      const Divider(),
                      const Text(
                        'Adjustment history',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (record.invoice!.recurringDiscount > 0)
                        Text(
                          'Recurring concession at issue • ${SchoolFinance.pkr(record.invoice!.recurringDiscount)}',
                        ),
                      if (history.isEmpty &&
                          record.invoice!.recurringDiscount == 0)
                        const Text('No adjustments yet.'),
                      for (final row in history)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${row['category']} · ${SchoolFinance.pkr(row['delta_pkr'] as num)}',
                          ),
                          subtitle: Text(
                            '${row['reason']}\n${row['created_at']}',
                          ),
                        ),
                    ],
                  ),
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
                child: const Text('Apply adjustment'),
              ),
            ],
          ),
        ),
      );
      if (result == true && mounted) {
        await SchoolFinance.adjustInvoice(
          record.invoice!,
          category,
          int.parse(amount),
          reason,
        );
        _message('Invoice adjusted successfully.');
      }
    } catch (error) {
      _message('Unable to adjust invoice: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _discount(_FeeView record) async {
    final invoice = record.invoice;
    if (_saving || invoice == null || invoice.balance <= 0) return;
    setState(() => _saving = true);
    try {
      final history = await SchoolFinance.adjustments(invoice.id);
      if (!mounted) return;
      final previous = history
          .where((r) => r['category'] == 'Discount')
          .fold<int>(
            invoice.recurringDiscount,
            (n, r) => n - (r['delta_pkr'] as num).toInt(),
          );
      final request = await showDialog<ConcessionRequest>(
        context: context,
        builder: (_) => FeeConcessionDialog(
          invoice: invoice,
          name: record.student.name,
          previous: previous,
        ),
      );
      if (!mounted || request == null) return;
      var sibling = '';
      if (request.sibling.isNotEmpty) {
        final match = await SchoolFinance.siblingName(
          invoice.studentId,
          request.sibling,
        );
        if (!mounted) return;
        if (match == null) {
          _message('Enter a different enrolled student’s admission number.');
          return;
        }
        sibling = match;
      }
      final reason = [
        request.type,
        request.basis,
        if (sibling.isNotEmpty) 'Sibling #${request.sibling}',
      ].join(' • ');
      final money = SchoolFinance.pkr;
      final agreed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: const Text('Confirm discount'),
          content: Text(
            [
              '${record.student.name} • ${invoice.studentId} • ${invoice.month}',
              reason,
              if (sibling.isNotEmpty)
                'Confirm you verified that $sibling is this student’s sibling.',
              if (previous > 0) 'Earlier discounts: ${money(previous)}',
              'Additional discount: ${money(request.amount)}',
              'Revised invoice: ${money(invoice.amountDue - request.amount)}',
              'Paid: ${money(invoice.paid)}',
              'Remaining: ${money(invoice.balance - request.amount)}',
            ].join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                sibling.isEmpty ? 'Apply discount' : 'Verified, apply',
              ),
            ),
          ],
        ),
      );
      if (!mounted || agreed != true) return;
      if (sibling.isNotEmpty) {
        final current = await SchoolFinance.siblingName(
          invoice.studentId,
          request.sibling,
        );
        if (!mounted) return;
        if (current != sibling) {
          _message('Student details changed. Review the concession again.');
          return;
        }
      }
      await SchoolFinance.adjustInvoice(
        invoice,
        'Discount',
        request.amount,
        reason,
      );
      _message('Discount applied. Check Adjust invoice for the history.');
    } catch (_) {
      _message(
        'Could not verify the discount. Check invoice history before retrying.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _feeActions(_FeeView record, {bool desktop = false}) {
    final actions = <Widget>[
      TextButton.icon(
        onPressed: _saving
            ? null
            : () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        FeeLedgerScreen(student: record.student, month: _month),
                  ),
                );
              },
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('Ledger'),
      ),
      if (!desktop || !record.isPaid) _recordAction(record),
      FutureBuilder<bool>(
        future: _canManageFees,
        builder: (context, snapshot) => snapshot.data == true
            ? TextButton(
                onPressed: _saving ? null : () => _editMonthlyFee(record),
                child: const Text('Manage fee'),
              )
            : const SizedBox.shrink(),
      ),
    ];
    actions.add(
      FutureBuilder<bool>(
        future: _canManageFees,
        builder: (context, snapshot) => snapshot.data == true
            ? TextButton(
                onPressed: _saving
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RecurringConcessionsScreen(
                              admission: record.student.id,
                              name: record.student.name,
                            ),
                          ),
                        );
                      },
                child: const Text('Recurring concessions'),
              )
            : const SizedBox.shrink(),
      ),
    );
    if (record.isBilled) {
      actions.add(
        FutureBuilder<bool>(
          future: _canManageFees,
          builder: (context, snapshot) => snapshot.data == true
              ? TextButton(
                  onPressed: _saving ? null : () => _adjustInvoice(record),
                  child: const Text('Adjust invoice'),
                )
              : const SizedBox.shrink(),
        ),
      );
    }
    if (record.isBilled && record.balance > 0) {
      actions.add(
        FutureBuilder<bool>(
          future: _canManageFees,
          builder: (context, snapshot) => snapshot.data == true
              ? TextButton(
                  onPressed: _saving ? null : () => _discount(record),
                  child: const Text('Discount'),
                )
              : const SizedBox.shrink(),
        ),
      );
    }
    return desktop
        ? Row(mainAxisSize: MainAxisSize.min, children: actions)
        : Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          );
  }

  Future<void> _createInvoice(_FeeView record) async {
    if (_saving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Generate monthly invoice'),
        content: Text(
          'Generate the invoice for ${record.student.name} using the individual monthly fee, or the active class fee structure if no individual fee applies? Any recurring concession for this month will be applied automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Generate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);

    try {
      await SchoolFinance.createInvoice(
        studentId: record.student.id,
        month: _month,
      );

      _message('Monthly invoice generated.');
    } catch (error) {
      _message('Unable to create invoice: $error');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _recordPayment(_FeeView record, {bool full = false}) async {
    if (_saving || record.invoice == null) return;

    final int? amount;
    if (full) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Settle current month?'),
          content: Text(
            'Confirm payment received from ${record.student.name}: ${SchoolFinance.pkr(record.balance)}. This settles only the current month and creates a receipt.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm payment'),
            ),
          ],
        ),
      );
      amount = confirmed == true ? record.balance : null;
    } else {
      amount = await _askAmount(
        title: 'Partial payment for $_month',
        studentName: record.student.name,
        label: 'Payment amount (PKR)',
        maximum: record.balance,
      );
    }
    if (amount == null || !mounted || _saving) return;

    setState(() => _saving = true);

    try {
      final accountId = await FinancialAccountPicker.select(
        context,
        title: 'Select Receiving Account',
        amount: amount,
      );

      if (accountId == null || !mounted) return;

      await SchoolFinance.recordPayment(
        invoice: record.invoice!,
        amount: amount,
        accountId: accountId,
      );

      _message('Payment of ${SchoolFinance.pkr(amount)} saved.');
    } catch (error) {
      _message('Unable to record payment: $error');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolAuthGate(
      child: StreamBuilder<List<SchoolStudent>>(
        stream: SchoolRecords.students(),
        builder: (context, studentSnapshot) {
          if (studentSnapshot.hasError) {
            return _statusPage(
              'Unable to load students: ${studentSnapshot.error}',
            );
          }

          if (!studentSnapshot.hasData) {
            return _loading();
          }

          final students = studentSnapshot.data!;

          return StreamBuilder<List<SchoolInvoice>>(
            stream: SchoolFinance.invoices(_month, includePrior: true),
            builder: (context, invoiceSnapshot) {
              if (invoiceSnapshot.hasError) {
                return _statusPage(
                  'Unable to load invoices: ${invoiceSnapshot.error}',
                );
              }

              if (!invoiceSnapshot.hasData) {
                return _loading();
              }

              final grouped = <String, List<SchoolInvoice>>{};
              for (final invoice in invoiceSnapshot.data!) {
                (grouped[invoice.studentId] ??= []).add(invoice);
              }
              final allRecords = students.map((student) {
                final ledger = StudentFeeLedger(
                  student.id,
                  _month,
                  grouped[student.id] ?? const [],
                );
                return _FeeView(student, ledger.current, ledger.prior);
              }).toList();
              final arrears = allRecords.fold<int>(0, (n, r) => n + r.prior);

              final billed = allRecords.fold<int>(
                0,
                (sum, record) => sum + record.billed,
              );

              final collected = allRecords.fold<int>(
                0,
                (sum, record) => sum + record.paid,
              );

              final outstanding = billed - collected;

              final paidCount = allRecords
                  .where((record) => record.isPaid)
                  .length;

              final billedCount = allRecords
                  .where((record) => record.isBilled)
                  .length;

              final query = _searchController.text.trim().toLowerCase();

              final records = allRecords.where((record) {
                final student = record.student;

                final text = '${student.name} ${student.id} ${student.grade}'
                    .toLowerCase();

                final matchesSearch = query.isEmpty || text.contains(query);

                final matchesFilter = switch (_filter) {
                  'Paid' => record.isPaid && record.prior == 0,
                  'Due' => record.total > 0,
                  'Prior dues' => record.prior > 0,
                  'Not billed' => !record.isBilled,
                  _ => true,
                };

                return matchesSearch && matchesFilter;
              }).toList();

              return SchoolPage(
                title: 'Fees',
                child: PageContent(
                  title: 'Fee management',
                  subtitle:
                      '${SchoolFinance.monthLabel(_currentMonth)} · Supabase records',
                  children: [
                    _overview(billed, collected),

                    const SizedBox(height: 16),

                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 550;

                        final width = wide
                            ? (constraints.maxWidth - 12) / 2
                            : constraints.maxWidth;

                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: width,
                              child: MetricTile(
                                label: 'Total outstanding',
                                value: SchoolFinance.pkr(outstanding + arrears),
                                note:
                                    'Prior dues ${SchoolFinance.pkr(arrears)}',
                                accent: SchoolColors.red,
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: MetricTile(
                                label: 'Paid this month',
                                value: '$paidCount / $billedCount',
                                note: 'Fully paid / billed students',
                                accent: SchoolColors.gold,
                              ),
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 22),

                    FutureBuilder<bool>(
                      future: _canManageFees,
                      builder: (context, snapshot) {
                        if (snapshot.data != true) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: const Text('Monthly billing'),
                            onPressed: _saving
                                ? null
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const MonthlyBillingScreen(),
                                      ),
                                    );
                                  },
                          ),
                        );
                      },
                    ),

                    SectionHeading(
                      'Student fee records',
                      trailing: TextButton.icon(
                        onPressed: () {
                          Navigator.pushNamed(context, '/cash-receipts');
                        },
                        icon: const Icon(Icons.history_rounded),
                        label: const Text('Payment receipts'),
                      ),
                    ),

                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search student, admission no. or class',
                      ),
                    ),

                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final status in [
                          'All',
                          'Due',
                          'Prior dues',
                          'Paid',
                          'Not billed',
                        ])
                          ChoiceChip(
                            label: Text(status),
                            selected: _filter == status,

                            onSelected: (_) {
                              setState(() {
                                _filter = status;
                              });
                            },
                          ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    Text(
                      '${records.length} matching records',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 10),

                    if (records.isEmpty)
                      const SchoolNotice(
                        'No records match your search.',
                        icon: Icons.search_off_rounded,
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth >= 780) {
                            return _desktopTable(records);
                          }

                          return Column(
                            children: [
                              for (final record in records) ...[
                                _mobileCard(record),
                                const SizedBox(height: 10),
                              ],
                            ],
                          );
                        },
                      ),

                    const SizedBox(height: 16),

                    Text(
                      'Financial records are stored in Supabase. Record only verified payments. A payment entry does not initiate a bank transaction.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _overview(int billed, int collected) {
    final progress = billed == 0 ? 0.0 : collected / billed;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: SchoolColors.ink,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: SchoolColors.gold,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'MONTHLY FEE OVERVIEW',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Text(
            SchoolFinance.pkr(collected),
            style: const TextStyle(
              fontSize: 30,
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 3),

          const Text(
            'Collected toward this month’s invoices',
            style: TextStyle(color: Color(0xFFDCE8FB)),
          ),

          const SizedBox(height: 16),

          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              minHeight: 9,
              value: progress,
              color: SchoolColors.gold,
              backgroundColor: Colors.white24,
            ),
          ),

          const SizedBox(height: 9),

          Text(
            '${(progress * 100).round()}% of ${SchoolFinance.pkr(billed)} billed',
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _recordAction(_FeeView record) {
    if (!record.isBilled) {
      return TextButton(
        onPressed: _saving ? null : () => _createInvoice(record),
        child: const Text('Generate invoice'),
      );
    }

    if (record.isPaid) {
      return const StatusTag('Paid', color: SchoolColors.green);
    }

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton(
          onPressed: _saving ? null : () => _recordPayment(record, full: true),
          child: const Text('Pay current month'),
        ),
        TextButton(
          onPressed: _saving ? null : () => _recordPayment(record),
          child: const Text('Partial payment'),
        ),
      ],
    );
  }

  Widget _desktopTable(List<_FeeView> records) {
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          dataRowMinHeight: 64,
          dataRowMaxHeight: double.infinity,
          columnSpacing: 24,
          columns: const [
            DataColumn(label: Text('Student')),
            DataColumn(label: Text('Class')),
            DataColumn(label: Text('Billed')),
            DataColumn(label: Text('Paid')),
            DataColumn(label: Text('Current balance')),
            DataColumn(label: Text('Prior dues')),
            DataColumn(label: Text('Total due')),
            DataColumn(label: Text('This month')),
            DataColumn(label: Text('Actions')),
          ],
          rows: records.map((record) {
            final student = record.student;

            return DataRow(
              cells: [
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        student.id,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                DataCell(Text(student.grade)),
                DataCell(
                  Text(
                    record.isBilled
                        ? SchoolFinance.pkr(record.billed)
                        : 'Not billed',
                  ),
                ),
                DataCell(
                  Text(record.isBilled ? SchoolFinance.pkr(record.paid) : '—'),
                ),
                DataCell(
                  Text(
                    record.isBilled ? SchoolFinance.pkr(record.balance) : '—',
                  ),
                ),
                DataCell(Text(SchoolFinance.pkr(record.prior))),
                DataCell(Text(SchoolFinance.pkr(record.total))),
                DataCell(
                  StatusTag(
                    record.isPaid
                        ? 'Paid'
                        : record.isBilled
                        ? 'Due'
                        : 'Not billed',
                    color: record.isPaid
                        ? SchoolColors.green
                        : record.isBilled
                        ? SchoolColors.red
                        : SchoolColors.gold,
                  ),
                ),
                DataCell(_feeActions(record, desktop: true)),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _mobileCard(_FeeView record) {
    final student = record.student;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Color(0xFFFFE8A1),
                  child: Icon(Icons.person_outline, color: SchoolColors.ink),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${student.id} · ${student.grade}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
            if (record.prior > 0)
              const StatusTag('Prior dues', color: SchoolColors.red)
            else if (!record.isBilled)
              const StatusTag('Not billed', color: SchoolColors.gold)
            else
              StatusTag(
                record.isPaid ? 'Paid' : 'Due',
                color: record.isPaid ? SchoolColors.green : SchoolColors.red,
              ),
            const Divider(height: 25),

            Wrap(
              spacing: 22,
              runSpacing: 12,
              children: [
                _amountColumn(
                  'Billed',
                  record.isBilled ? SchoolFinance.pkr(record.billed) : '—',
                ),
                _amountColumn(
                  'Paid',
                  record.isBilled ? SchoolFinance.pkr(record.paid) : '—',
                ),
                _amountColumn(
                  'Current balance',
                  record.isBilled ? SchoolFinance.pkr(record.balance) : '—',
                ),
                _amountColumn('Prior dues', SchoolFinance.pkr(record.prior)),
                _amountColumn('Total due', SchoolFinance.pkr(record.total)),
              ],
            ),

            ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: _feeActions(record),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _amountColumn(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _loading() {
    return const SchoolPage(
      title: 'Fees',
      child: Center(child: SchoolProgress()),
    );
  }

  Widget _statusPage(String message) {
    return SchoolPage(
      title: 'Fees',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(child: SchoolNotice(message)),
        ),
      ),
    );
  }
}
