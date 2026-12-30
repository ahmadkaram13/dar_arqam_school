import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'school_finance.dart';

class MonthlyBillingScreen extends StatefulWidget {
  const MonthlyBillingScreen({super.key});

  @override
  State<MonthlyBillingScreen> createState() => _MonthlyBillingScreenState();
}

class _MonthlyBillingScreenState extends State<MonthlyBillingScreen> {
  Map<String, dynamic>? data;
  bool busy = false;
  String? error;
  String? result;

  static const labels = {
    'already_invoiced': 'Already invoiced',
    'review_sibling': 'Review recurring sibling concession',
    'review_admission': 'Review admission session',
    'no_active_session': 'No active session for today',
    'missing_rate': 'No applicable fee',
    'individual': 'Individual fee',
    'class': 'Class fee',
  };

  @override
  void initState() {
    super.initState();
    request();
  }

  Future<void> request([String action = 'preview']) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final String? token = data?['token'];
      final response = await SchoolFinance.monthlyBilling(
        action,
        expected: action == 'generate' ? token : null,
      );
      if (!mounted) return;
      if (action == 'generate') {
        result = summary(response);
        data = await SchoolFinance.monthlyBilling('preview');
      } else {
        data = response;
      }
    } catch (e) {
      data = null;
      error = e is PostgrestException
          ? e.message
          : 'Unable to verify billing status. Refresh and check run history.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String summary(Map row) {
    if (row['no_session'] == true) return 'Skipped • No active session';
    if (row['code'] != null) return 'Error ${row['code']}';
    if (row['created'] == null) return 'Schedule updated';
    return "${row['created']} created • ${row['skipped']} skipped • "
        "${row['failed']} failed";
  }

  Future<void> confirm(String action, String title, String message) async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (agreed == true && mounted) await request(action);
  }

  Widget historyTile(Map entry, Map names) {
    final at = DateTime.parse(entry['ran_at'] as String)
        .toUtc()
        .add(const Duration(hours: 5));
    final info = entry['result'] as Map;
    final errors = info['errors'] as List? ?? const [];
    return ListTile(
      title: Text(
        "${DateFormat('dd MMM yyyy, HH:mm').format(at)} PKT"
        " • ${entry['action']}",
      ),
      subtitle: Text(
        [
          summary(info),
          for (final e in errors)
            "${names[e['student']] ?? 'Former student'} • Error ${e['code']}",
        ].join('\n'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final rows = (d?['rows'] as List? ?? const []).cast<Map>();
    final ready = rows
        .where((r) => r['status'] == 'class' || r['status'] == 'individual')
        .toList();
    final total = ready.fold<num>(0, (n, r) => n + (r['amount'] as num));
    final enabled = d?['enabled'] == true;
    final names = {for (final r in rows) r['student']: r['student_name']};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly billing'),
        actions: [
          IconButton(
            tooltip: 'Refresh preview',
            onPressed: busy ? null : () => request(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (busy) const SchoolProgress.line(),
            if (result != null) Text(result!),
            if (error != null) ...[
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              TextButton(
                onPressed: () => request(),
                child: const Text('Refresh'),
              ),
            ],
            if (d != null) ...[
              Text(
                SchoolFinance.monthLabel(DateTime.parse(d['month'] as String)),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text("Due ${d['due']} • Previous balances stay separate"),
              Card(
                child: SwitchListTile(
                  value: enabled,
                  title: const Text('Automatic invoices'),
                  subtitle: const Text(
                    'Checks daily at 12:05 AM PKT for missing invoices in the current month.',
                  ),
                  onChanged: busy
                      ? null
                      : (on) => confirm(
                          on ? 'enable' : 'disable',
                          on
                              ? 'Enable automatic billing?'
                              : 'Pause automatic billing?',
                          on
                              ? 'The next daily check will create real invoices for eligible students. This includes new admissions and late fee setup. Invoices are due on the 10th, even if issued later.'
                              : 'Future scheduled checks will stop. Existing invoices will stay unchanged.',
                        ),
                ),
              ),
              if (d['session'] == null)
                const Text(
                  'No active session covers today. Open Academic sessions from the dashboard to review dates.',
                ),
              const SizedBox(height: 14),
              Text(
                '${ready.length} ready • ${SchoolFinance.pkr(total)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final r in rows)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text("${r['student_name']} • ${r['admission']}"),
                  subtitle: Text(
                    [
                      labels[r['status']] ?? 'Review',
                      if (ready.contains(r) && (r['discount_pkr'] ?? 0) > 0)
                        "Gross ${SchoolFinance.pkr(r['gross_pkr'] as num)} • "
                            "Concession ${SchoolFinance.pkr(r['discount_pkr'] as num)}",
                      if (ready.contains(r))
                        "Net ${SchoolFinance.pkr(r['amount'] as num)}",
                      if (r['prior_balance'] != 0)
                        "Prior dues ${SchoolFinance.pkr(r['prior_balance'] as num)}",
                    ].join(' • '),
                  ),
                ),
              FilledButton.icon(
                onPressed: busy || ready.isEmpty
                    ? null
                    : () => confirm(
                        'generate',
                        'Generate invoices now?',
                        "Create ${ready.length} invoices for ${SchoolFinance.pkr(total)} "
                            "due ${d['due']}? This writes financial records. "
                            "Existing invoices and previous balances will stay unchanged.",
                      ),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Generate ready invoices'),
              ),
              const SizedBox(height: 24),
              Text(
                'Recent activity',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if ((d['history'] as List).isEmpty) const Text('No runs yet.'),
              for (final entry in d['history'] as List)
                historyTile(entry as Map, names),
            ],
          ],
        ),
      ),
    );
  }
}
