import 'campus_controls.dart';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../services/financial_account_picker.dart';
import '../services/supabase_service.dart';
import 'design_foundation.dart';

typedef _Row = Map<String, dynamic>;

class OperationsScreen extends StatefulWidget {
  const OperationsScreen({super.key});

  @override
  State<OperationsScreen> createState() => _OperationsState();
}

class _OperationsState extends State<OperationsScreen> {
  final client = SupabaseService.client;
  late final String? user = client.auth.currentUser?.id;
  _Row data = {};
  bool busy = false;
  String? error;

  List<_Row> rows(String key) => (data[key] as List).cast<_Row>();
  String money(dynamic amount) =>
      'PKR ${NumberFormat('#,##0', 'en').format(amount)}';

  @override
  void initState() {
    super.initState();
    run();
  }

  Future<void> run([String action = 'view', _Row? fields]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (user == null || user != client.auth.currentUser?.id) {
        throw StateError('Sign in again');
      }
      final result = await client.rpc(
        'school_operations_v1',
        params: {
          'p_action': action,
          'p_data': fields == null
              ? <String, dynamic>{}
              : {...fields, 'request': const Uuid().v4()},
        },
      );
      if (!mounted) return;
      if (user != client.auth.currentUser?.id) {
        throw StateError('Session changed');
      }
      data = _Row.from(result as Map);
      error = null;
    } on PostgrestException catch (e) {
      error = e.code == 'P0001' ? e.message : 'Unable to complete this request. Check access and submitted values.';
    } catch (_) {
      error = 'Could not confirm the result. Refresh and check activity before retrying.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          if (error != null) data = {};
        });
      }
    }
  }

  Future<void> edit(String action, String title, [_Row? item]) async {
    final form = GlobalKey<FormState>();
    final values = <String, dynamic>{'id': item?['id'] ?? const Uuid().v4()};
    if (item != null) values['revision'] = item['revision'];
    final staff = rows('staff');
    Widget field(
      String key,
      String label,
      int limit, {
      int? min,
      String? initial,
    }) {
      return TextFormField(
        initialValue: initial,
        decoration: InputDecoration(labelText: label),
        keyboardType: min == null ? TextInputType.text : TextInputType.number,
        validator: (input) {
          final text = input?.trim() ?? '';
          if (min == null) {
            if (text.length < (key == 'note' ? 2 : 1) || text.length > limit) {
              return 'Enter ${key == "note" ? 2 : 1}–$limit characters';
            }
            values[key] = text;
          } else {
            final n = int.tryParse(text, radix: 10);
            if (n == null || n < min || n > limit) {
              return 'Whole number $min–$limit';
            }
            values[key] = n;
          }
          return null;
        },
      );
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        title: Text(title),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 18,
              children: [
                if (action == 'item') ...[
                  field('name', 'Item name', 80),
                  field('unit', 'Unit (e.g. boxes)', 24),
                  field(
                    'minimum',
                    'Low stock threshold',
                    2147483647,
                    min: 0,
                    initial: '0',
                  ),
                ] else if (action == 'draft') ...[
                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Staff member',
                    ),
                    items: [
                      for (final s in staff)
                        DropdownMenuItem<String>(
                          value: s['id'] as String,
                          child: Text(
                            "${s['name']} · ${s['role']} · ${s['id'].toString().substring(0, 6)}",
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => values['staff_id'] = v,
                    validator: (v) => v == null ? 'Select staff' : null,
                  ),
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Salary month (YYYY-MM)',
                    ),
                    initialValue: data['month'].toString().substring(0, 7),
                    validator: (v) {
                      if (!RegExp(r'^[1-9][0-9]{3}-(0[1-9]|1[0-2])$')
                          .hasMatch(v ?? '')) {
                        return 'Use YYYY-MM';
                      }
                      values['month'] = '$v-01';
                      return null;
                    },
                  ),
                  field('basic', 'Basic pay (PKR)', 100000000, min: 1),
                  field(
                    'bonus',
                    'Bonus (PKR)',
                    100000000,
                    min: 0,
                    initial: '0',
                  ),
                  field(
                    'deductions',
                    'Deductions (PKR)',
                    200000000,
                    min: 0,
                    initial: '0',
                  ),
                  FormField<bool>(
                    validator: (_) {
                      final total =
                          (values['basic'] ?? 0) + (values['bonus'] ?? 0);
                      return total <= (values['deductions'] ?? 0)
                          ? 'Net salary must be positive'
                          : null;
                    },
                    builder: (state) => Text(state.errorText ?? ''),
                  ),
                ] else ...[
                  Text(
                    "${item!['name']} · ${item['quantity']} ${item['unit']} available",
                  ),
                  field(
                    'quantity',
                    'Quantity',
                    action == 'issue'
                        ? item['quantity'] as int
                        : 2147483647 - (item['quantity'] as int),
                    min: 1,
                  ),
                  field('note', 'Reference or reason', 250),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (mounted && ok == true) await run(action, values);
  }

  Future<void> change(_Row row, String action, String label) async {
    final fields = <String, dynamic>{'id': row['id'], 'state': row['state']};
    if (action == 'pay') {
      String? account;
      try {
        account = await FinancialAccountPicker.select(
          context,
          title: 'Salary account',
          amount: row['net'] as int,
          isDebit: true,
        );
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not load accounts. No salary payment was recorded.',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted || account == null) return;
      fields.addAll({'account': account, 'confirm': true, 'net': row['net']});
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: Text('$label?'),
        content: Text(
          "${row['staff_name']} · ${row['month'].toString().substring(0, 7)}\n"
          "Net salary ${money(row['net'])}"
          "${action == 'pay' ? '\n\nConfirm only if already paid outside the app and not entered in Expenses. This records a Salary expense and debits the selected account. No money is transferred.' : ''}",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (mounted && ok == true) await run(action, fields);
  }

  Widget inventory() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      SchoolButton(
        label: 'Add item',
        onPressed: () => edit('item', 'Add item'),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Stock movements change quantities only. Record purchases in Expenses.',
        ),
      ),
      if (rows('items').isEmpty)
        const SchoolNotice('Add an item, then receive opening stock.'),
      for (final r in rows('items'))
        Card(
          child: ExpansionTile(
            title: Text(r['name'] as String),
            subtitle: Text(
              "${r['quantity']} ${r['unit']} · Minimum ${r['minimum']}"
              "${r['quantity'] <= r['minimum'] ? ' · Low stock' : ''}",
            ),
            children: [
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => edit('receive', 'Receive stock', r),
                    child: const Text('Receive'),
                  ),
                  TextButton(
                    onPressed: r['quantity'] == 0
                        ? null
                        : () => edit('issue', 'Issue stock', r),
                    child: const Text('Issue'),
                  ),
                ],
              ),
            ],
          ),
        ),
    ],
  );

  Widget payroll() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (rows('staff').isEmpty)
        const SchoolNotice('Add active staff before creating payroll.')
      else
        SchoolButton(
          label: 'Draft salary',
          onPressed: () => edit('draft', 'Draft salary'),
        ),
      if (rows('salaries').isEmpty)
        const SchoolNotice(
          'No salaries recorded.',
          icon: Icons.payments_outlined,
        ),
      for (final r in rows('salaries'))
        Card(
          child: ExpansionTile(
            key: ValueKey(r['id']),
            title: Text(
              "${r['staff_name']} · ${r['month'].toString().substring(0, 7)}",
            ),
            subtitle: Text("${money(r['net'])} · ${r['state']}"),
            children: [
              ListTile(
                title: Text(
                  "Basic ${money(r['basic'])} + bonus ${money(r['bonus'])}"
                  " − deductions ${money(r['deductions'])}",
                ),
                subtitle: Text(
                  "Staff ID ${r['staff_id']}"
                  "${r['expense'] == null ? '' : '\nExpense ${r['expense']}'}",
                ),
              ),
              Wrap(
                children: [
                  if (r['state'] == 'draft')
                    FilledButton(
                      onPressed: () => change(r, 'approve', 'Approve'),
                      child: const Text('Approve'),
                    ),
                  if (r['state'] == 'approved' &&
                      r['month'].compareTo(data['month']) <= 0)
                    FilledButton(
                      onPressed: () => change(r, 'pay', 'Record paid'),
                      child: const Text('Record paid'),
                    ),
                  if (['draft', 'approved'].contains(r['state']))
                    TextButton(
                      onPressed: () => change(r, 'cancel', 'Cancel salary'),
                      child: const Text('Cancel salary'),
                    ),
                ],
              ),
            ],
          ),
        ),
    ],
  );

  Widget history() => ListView(
    children: [
      ListTile(
        title: Text(
          rows('history').isEmpty ? 'No activity yet.' : 'Latest 100 changes',
        ),
      ),
      for (final h in rows('history'))
        ListTile(
          title: Text(
            "${h['action']} · ${h['snapshot']['name'] ?? h['snapshot']['staff_name']}",
          ),
          subtitle: Text(
            "${h['request']['note'] != null ? "${h['request']['quantity']} · ${h['request']['note']} → ${h['snapshot']['quantity']} left" : h['snapshot']['month'] ?? ''}\n"
            "${DateFormat('dd MMM yyyy HH:mm').format(DateTime.parse(h['logged'] as String).toUtc().add(const Duration(hours: 5)))} PKT\nActor ${h['actor']}",
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    animationDuration: SchoolMotion.duration(
      context,
      const Duration(milliseconds: 220),
    ),
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Operations'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: busy ? null : () => run(),
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: const TabBar(
          isScrollable: true,
          tabs: [
            Tab(text: 'Inventory'),
            Tab(text: 'Payroll'),
            Tab(text: 'Activity'),
          ],
        ),
      ),
      body: busy
          ? const Center(child: SchoolProgress())
          : error != null
          ? ListView(children: [CampusRetry(error!, () => run())])
          : TabBarView(children: [inventory(), payroll(), history()]),
    ),
  );
}
