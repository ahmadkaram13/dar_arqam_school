import 'school_theme.dart';
import 'design_foundation.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'school_finance.dart';

class RecurringConcessionsScreen extends StatefulWidget {
  const RecurringConcessionsScreen({
    super.key,
    required this.admission,
    required this.name,
  });

  final String admission;
  final String name;

  @override
  State<RecurringConcessionsScreen> createState() =>
      _RecurringConcessionsScreenState();
}

class _RecurringConcessionsScreenState
    extends State<RecurringConcessionsScreen> {
  static const reasons = [
    'Sibling concession',
    'Merit scholarship',
    'Financial assistance',
    'General discount',
  ];

  final rate = TextEditingController();
  final sibling = TextEditingController();
  DateTime? base;
  List<Map> rules = [];
  String reason = reasons.first;
  bool percentage = false;
  int start = 1;
  int duration = 0;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    run('list');
  }

  @override
  void dispose() {
    rate.dispose();
    sibling.dispose();
    super.dispose();
  }

  DateTime month(int offset) => DateTime(base!.year, base!.month + offset);
  String label(int offset) => SchoolFinance.monthLabel(month(offset));
  String date(int offset) => '${SchoolFinance.monthKey(month(offset))}-01';

  Future<bool> confirm(String title, String description, String action) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            actionsOverflowButtonSpacing: 8,
            scrollable: true,
            title: Text(title),
            content: Text(description),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Back'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  String describe(Map rule) {
    final value = rule['percent'] == true
        ? "${rule['rate']}%"
        : SchoolFinance.pkr(rule['rate'] as num);
    final from = SchoolFinance.monthLabel(
      DateTime.parse(rule['starts'] as String),
    );
    final until = rule['ends'] == null
        ? 'until cancelled'
        : "through ${SchoolFinance.monthLabel(DateTime.parse(rule['ends'] as String))}";
    return "${rule['reason']} • $value\n$from $until";
  }

  Future<void> run(String action, [Map? rule]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final fields = <String, dynamic>{};
      if (action == 'add') {
        final value = int.tryParse(rate.text);
        if (value == null ||
            value < 1 ||
            value > (percentage ? 100 : 100000000)) {
          error = percentage
              ? 'Enter 1–100 percent.'
              : 'Enter Rs. 1–100,000,000.';
          return;
        }
        final number = sibling.text.trim();
        final isSibling = reason == reasons.first;
        String? relative;
        if (isSibling) {
          relative = await SchoolFinance.siblingName(widget.admission, number);
          if (!mounted) return;
          if (relative == null) {
            error = 'Enter the admission number of another enrolled student.';
            return;
          }
        }
        fields.addAll({
          'p_reason': reason,
          'p_percent': percentage,
          'p_rate': value,
          'p_start': date(start),
          if (duration > 0) 'p_end': date(start + duration - 1),
          if (isSibling) 'p_sibling': number,
        });
        final approved = await confirm(
          'Save recurring concession?',
          [
            '${widget.name} • ${widget.admission}',
            reason,
            if (relative != null)
              'Confirm that $relative (#$number) is a sibling.',
            percentage
                ? '$value% of each new invoice'
                : '${SchoolFinance.pkr(value)} per invoice',
            duration == 0
                ? 'From ${label(start)} until cancelled'
                : '${label(start)} through ${label(start + duration - 1)}',
            'Existing invoices will stay unchanged.',
          ].join('\n\n'),
          isSibling ? 'Verified, save' : 'Save',
        );
        if (!approved || !mounted) return;
      } else if (action == 'cancel' && rule != null) {
        final approved = await confirm(
          'Stop this concession?',
          '${widget.name}\n${describe(rule)}\n\nThis stops the rule for all '
              'new invoices. Existing discounts stay on issued invoices.',
          'Stop rule',
        );
        if (!approved || !mounted) return;
        fields['p_rule'] = rule['id'];
      }
      final response = await SchoolFinance.recurringConcessions(
        widget.admission,
        action,
        fields,
      );
      if (!mounted) return;
      final next = DateTime.parse(response['month'] as String);
      if (base != next || action == 'add') {
        start = 1;
        duration = 0;
        rate.clear();
        sibling.clear();
      }
      base = next;
      rules = (response['rules'] as List).cast<Map>();
      if (action != 'list') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == 'add' ? 'Concession saved.' : 'Rule stopped.',
            ),
          ),
        );
      }
    } on PostgrestException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Unable to verify the change. Refresh before trying again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recurring concessions'),
        actions: [
          IconButton(
            tooltip: 'Refresh rules',
            onPressed: busy ? null : () => run('list'),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: AbsorbPointer(
              absorbing: busy,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    '${widget.name} • ${widget.admission}',
                    style: style.titleLarge,
                  ),
                  if (busy) const SchoolProgress.line(),
                  if (base != null) ...[
                    const SizedBox(height: 16),
                    Text('New rule', style: style.titleMedium),
                    const Text(
                      'One rule per month. Fixed amounts are capped at the '
                      'invoice total. Percentages round to the nearest rupee.',
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      itemHeight: null,
                      menuMaxHeight: 360,
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                      isDense: false,
                      initialValue: reason,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Reason'),
                      items: [
                        for (final r in reasons)
                          DropdownMenuItem(value: r, child: Text(r)),
                      ],
                      onChanged: (v) => setState(() => reason = v ?? reason),
                    ),
                    if (reason == reasons.first) ...[
                      const SizedBox(height: 18),
                      TextField(
                        controller: sibling,
                        decoration: const InputDecoration(
                          labelText: 'Sibling admission number',
                        ),
                      ),
                      const Text(
                        'If the sibling leaves, review this rule before issuing more invoices.',
                      ),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Use percentage'),
                      value: percentage,
                      onChanged: (v) => setState(() {
                        rate.clear();
                        percentage = v;
                      }),
                    ),
                    TextField(
                      controller: rate,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: percentage
                            ? 'Percentage (1–100)'
                            : 'Monthly discount (PKR)',
                      ),
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<int>(
                      itemHeight: null,
                      menuMaxHeight: 360,
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                      isDense: false,
                      isExpanded: true,
                      key: ValueKey('start-$base-$start'),
                      initialValue: start,
                      decoration: const InputDecoration(
                        labelText: 'First billing month',
                      ),
                      items: [
                        for (var i = 0; i <= 24; i++)
                          DropdownMenuItem(value: i, child: Text(label(i))),
                      ],
                      onChanged: (v) => setState(() => start = v ?? start),
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<int>(
                      itemHeight: null,
                      menuMaxHeight: 360,
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                      isDense: false,
                      key: ValueKey('duration-$duration'),
                      initialValue: duration,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Duration'),
                      items: [
                        const DropdownMenuItem(
                          value: 0,
                          child: Text('Until cancelled'),
                        ),
                        for (var i = 1; i <= 36; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              '$i mo • through ${label(start + i - 1)}',
                            ),
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => duration = v ?? duration),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy ? null : () => run('add'),
                      child: const Text('Review rule'),
                    ),
                  ],
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (base != null) ...[
                    const Divider(height: 32),
                    Text('Rule history', style: style.titleMedium),
                    if (rules.isEmpty)
                      const Text('No recurring concessions yet.'),
                    for (final rule in rules)
                      Card(
                        child: SchoolActionTile(
                          title: Text(describe(rule)),
                          subtitle: Text(
                            [
                              rule['state'].toString(),
                              if (rule['sibling'] != null)
                                "Sibling #${rule['sibling']}",
                            ].join(' • '),
                          ),
                          trailing:
                              ['Ended', 'Cancelled'].contains(rule['state'])
                              ? null
                              : TextButton(
                                  onPressed: () => run('cancel', rule),
                                  child: const Text('Stop'),
                                ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
