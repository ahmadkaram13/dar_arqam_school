import 'design_foundation.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import '../services/paged_rows.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class FinancialAuditLogsScreen extends StatefulWidget {
  const FinancialAuditLogsScreen({super.key});

  @override
  State<FinancialAuditLogsScreen> createState() =>
      _FinancialAuditLogsScreenState();
}

class _FinancialAuditLogsScreenState extends State<FinancialAuditLogsScreen> {
  final _client = SupabaseService.client;

  List<Map<String, dynamic>> _logs = [];

  bool _loading = true;

  String? _error;

  String _search = '';
  String _selectedModule = 'all';
  String _selectedAction = 'all';

  static const _modules = {
    'all': 'All modules',
    'fee_invoices': 'Fee invoices',
    'fee_payments': 'Fee payments',
    'fee_payment_reversals': 'Payment reversals',
    'fee_invoice_adjustments': 'Fee adjustments',
    'expenses': 'School expenses',
  };

  static DateTime _today() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 5));

    return DateTime(now.year, now.month, now.day);
  }

  DateTimeRange _range = DateTimeRange(
    start: _today().subtract(const Duration(days: 29)),
    end: _today(),
  );

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  DateTime _pakistanDateToUtc(DateTime date) {
    return DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).subtract(const Duration(hours: 5));
  }

  String _formatTime(dynamic value) {
    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Unknown date';

    final pakistanTime = date.toUtc().add(const Duration(hours: 5));

    return DateFormat('dd MMM yyyy, hh:mm a').format(pakistanTime);
  }

  Future<void> _loadLogs() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final userId = _client.auth.currentUser?.id;

      if (userId == null) {
        throw StateError('Sign in required.');
      }

      final school = await Get.find<AuthController>().getActiveSchoolId();

      final start = _pakistanDateToUtc(_range.start);

      final end = _pakistanDateToUtc(
        DateTime(_range.end.year, _range.end.month, _range.end.day + 1),
      );

      final logs = await fetchPagedRows<Map<String, dynamic>>((
        first,
        last,
      ) async {
        return await _client
            .from('financial_audit_logs')
            .select()
            .eq('school_id', school)
            .gte('created_at', start.toIso8601String())
            .lt('created_at', end.toIso8601String())
            .order('created_at', ascending: false)
            .order('id')
            .range(first, last);
      });

      if (!mounted) return;

      if (_client.auth.currentUser?.id != userId) {
        throw StateError('Account changed.');
      }

      setState(() => _logs = logs);
    } catch (_) {
      if (mounted) {
        setState(() {
          _logs = [];
          _error = 'Unable to load financial audit logs.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<Map<String, dynamic>> get _visibleLogs {
    final query = _search.trim().toLowerCase();

    return _logs.where((log) {
      final matchesModule =
          _selectedModule == 'all' || log['source_table'] == _selectedModule;

      final matchesAction =
          _selectedAction == 'all' || log['action'] == _selectedAction;

      final matchesSearch =
          query.isEmpty || log.toString().toLowerCase().contains(query);

      return matchesModule && matchesAction && matchesSearch;
    }).toList();
  }

  Future<void> _selectDateRange() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: _today(),
      initialDateRange: _range,
    );

    if (selected != null && mounted) {
      setState(() => _range = selected);

      await _loadLogs();
    }
  }

  Color _actionColor(String action) {
    switch (action) {
      case 'INSERT':
        return SchoolColors.green;

      case 'UPDATE':
        return SchoolColors.blue;

      case 'DELETE':
        return SchoolColors.red;

      default:
        return Colors.grey;
    }
  }

  String _actionLabel(String action) {
    switch (action) {
      case 'INSERT':
        return 'Created';

      case 'UPDATE':
        return 'Updated';

      case 'DELETE':
        return 'Deleted';

      default:
        return action;
    }
  }

  String _prettyData(dynamic value) {
    if (value == null) return 'Not applicable';

    return const JsonEncoder.withIndent('  ').convert(value);
  }

  void _showDetails(Map<String, dynamic> log) {
    final module =
        _modules[log['source_table']] ?? log['source_table'].toString();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        title: Text(module),
        content: SizedBox(
          width: 550,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Action: ${_actionLabel(log['action'].toString())}'),

                Text('Date: ${_formatTime(log['created_at'])}'),

                const SizedBox(height: 12),

                const Text(
                  'Performed by',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                SelectableText(
                  log['actor_id']?.toString() ??
                      'System / no authenticated user',
                ),

                const SizedBox(height: 12),

                const Text(
                  'Record ID',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                SelectableText(log['record_id'].toString()),

                const Divider(height: 24),

                const Text(
                  'Previous values',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: SchoolColors.red,
                  ),
                ),

                const SizedBox(height: 8),

                SelectableText(
                  _prettyData(log['old_data']),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),

                const SizedBox(height: 20),

                const Text(
                  'New values',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: SchoolColors.green,
                  ),
                ),

                const SizedBox(height: 8),

                SelectableText(
                  _prettyData(log['new_data']),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final logs = _visibleLogs;

    final dateFormat = DateFormat('dd MMM yyyy');

    return SchoolPage(
      title: 'Financial Audit Logs',

      leading: const BackButton(),

      action: IconButton(
        tooltip: 'Refresh logs',
        onPressed: _loading ? null : _loadLogs,
        icon: const Icon(Icons.refresh),
      ),

      child: PageContent(
        title: 'Financial Audit Logs',

        subtitle: 'Review automatically recorded financial activities',

        children: [
          if (_loading) const SchoolProgress.line(),

          if (_error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(_error!),
                    TextButton(
                      onPressed: _loadLogs,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),

          if (!_loading && _error == null)
            MetricTile(
              label: 'Recorded activities',
              value: '${logs.length}',
              note: 'Read-only audit history',
              accent: SchoolColors.blue,
            ),

          const SizedBox(height: 16),

          OutlinedButton.icon(
            onPressed: _loading ? null : _selectDateRange,

            icon: const Icon(Icons.date_range),

            label: Text(
              '${dateFormat.format(_range.start)}'
              ' - '
              '${dateFormat.format(_range.end)}',
            ),
          ),

          const SizedBox(height: 18),

          TextField(
            decoration: const InputDecoration(
              hintText: 'Search audit records...',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) {
              setState(() => _search = value);
            },
          ),

          const SizedBox(height: 18),

          DropdownButtonFormField<String>(
            itemHeight: null,
            menuMaxHeight: 360,
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            isDense: false,
            initialValue: _selectedModule,

            isExpanded: true,

            decoration: const InputDecoration(labelText: 'Financial module'),

            items: _modules.entries.map((entry) {
              return DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value),
              );
            }).toList(),

            onChanged: (value) {
              setState(() {
                _selectedModule = value ?? 'all';
              });
            },
          ),

          const SizedBox(height: 18),

          DropdownButtonFormField<String>(
            itemHeight: null,
            menuMaxHeight: 360,
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            isDense: false,
            isExpanded: true,
            initialValue: _selectedAction,

            decoration: const InputDecoration(labelText: 'Activity type'),

            items: const [
              DropdownMenuItem(value: 'all', child: Text('All activities')),
              DropdownMenuItem(value: 'INSERT', child: Text('Created')),
              DropdownMenuItem(value: 'UPDATE', child: Text('Updated')),
              DropdownMenuItem(value: 'DELETE', child: Text('Deleted')),
            ],

            onChanged: (value) {
              setState(() {
                _selectedAction = value ?? 'all';
              });
            },
          ),

          const SizedBox(height: 20),

          SectionHeading('Activity history (${logs.length})'),

          if (!_loading && _error == null && logs.isEmpty)
            const SchoolNotice(
              'No matching audit activities found.',
              icon: Icons.manage_search_rounded,
            ),

          if (!_loading && _error == null)
            for (final log in logs)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _actionColor(log['action'].toString())
                        .withValues(alpha: 0.12),

                    child: Icon(
                      Icons.history,
                      color: schoolInk(
                        context,
                        _actionColor(log['action'].toString()),
                      ),
                    ),
                  ),

                  title: Text(
                    _modules[log['source_table']] ??
                        log['source_table'].toString(),
                  ),

                  subtitle: Text(
                    '${_actionLabel(log['action'].toString())}\n'
                    '${_formatTime(log['created_at'])} PKT',
                  ),

                  isThreeLine: true,

                  trailing: const Icon(Icons.chevron_right),

                  onTap: () => _showDetails(log),
                ),
              ),
        ],
      ),
    );
  }
}
