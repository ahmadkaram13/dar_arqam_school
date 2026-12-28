import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import '../services/paged_rows.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class AccountReconciliationScreen extends StatefulWidget {
  const AccountReconciliationScreen({super.key});

  @override
  State<AccountReconciliationScreen> createState() =>
      _AccountReconciliationScreenState();
}

class _AccountReconciliationScreenState
    extends State<AccountReconciliationScreen> {
  final _client = SupabaseService.client;

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _history = [];

  bool _loading = true;
  bool _saving = false;
  bool _active = false;

  String? _school;
  String? _user;
  String? _error;

  String _money(num value) =>
      'Rs. ${NumberFormat.decimalPattern('en').format(value)}';

  String get _today {
    final now = DateTime.now().toUtc().add(
      const Duration(hours: 5),
    );

    return DateFormat('yyyy-MM-dd', 'en').format(now);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = _client.auth.currentUser?.id;

      if (user == null) {
        throw StateError('Sign in required.');
      }

      final school =
          await Get.find<AuthController>().getActiveSchoolId();

      final settings = await _client
          .from('school_fund_settings')
          .select('tracking_started_at')
          .eq('school_id', school)
          .maybeSingle();

      final accounts =
          await fetchPagedRows<Map<String, dynamic>>(
        (first, last) async {
          return await _client
              .from('school_fund_balances')
              .select(
                'account_id,account_name,account_kind,'
                'current_balance_pkr',
              )
              .eq('school_id', school)
              .eq('is_active', true)
              .order('account_name')
              .order('account_id')
              .range(first, last);
        },
      );

      final history =
          await fetchPagedRows<Map<String, dynamic>>(
        (first, last) async {
          return await _client
              .from('school_account_reconciliations')
              .select()
              .eq('school_id', school)
              .order('business_date', ascending: false)
              .order('id')
              .range(first, last);
        },
      );

      if (!mounted) return;

      if (_client.auth.currentUser?.id != user) {
        throw StateError('Account changed.');
      }

      setState(() {
        _accounts = accounts;
        _history = history;
        _school = school;
        _user = user;
        _active = settings?['tracking_started_at'] != null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to load reconciliation records.';
          _accounts = [];
          _history = [];
          _active = false;
          _school = null;
          _user = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _accountName(String id) {
    for (final row in _accounts) {
      if (row['account_id'] == id) {
        return row['account_name'].toString();
      }
    }

    return 'Archived or unavailable account';
  }

  Map<String, dynamic>? _openSession(String id) {
    for (final row in _history) {
      if (row['account_id'] == id &&
          row['status'] == 'open') {
        return row;
      }
    }

    return null;
  }

  Map<String, dynamic>? _lastClosed(String id) {
    for (final row in _history) {
      if (row['account_id'] == id &&
          row['status'] == 'closed') {
        return row;
      }
    }

    return null;
  }

  bool _closedToday(String id) {
    return _history.any(
      (row) =>
          row['account_id'] == id &&
          row['business_date'] == _today &&
          row['status'] == 'closed',
    );
  }

  Future<void> _perform(
    Map<String, dynamic> account,
    String action,
  ) async {
    if (_saving || _loading || !_active) return;

    final form = GlobalKey<FormState>();

    final expected =
        account['current_balance_pkr'] as num;

    final previous = _lastClosed(
      account['account_id'].toString(),
    );

    String amount = '';
    String note = '';

    if (action == 'open' && previous != null) {
      amount = previous['closing_actual_pkr'].toString();
    }

    final title = action == 'open'
        ? 'Open Cash Day'
        : action == 'close'
            ? 'Close Cash Day'
            : 'Reconcile Account';

    setState(() => _saving = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,

        builder: (dialogContext) => StatefulBuilder(
          builder: (context, update) {
            final actual = int.tryParse(amount);

            final difference = actual == null
                ? null
                : actual - expected;

            return AlertDialog(
              title: Text(title),

              content: SizedBox(
                width: 420,

                child: SingleChildScrollView(
                  child: Form(
                    key: form,

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        Text(
                          account['account_name'].toString(),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'Expected: ${_money(expected)}',
                        ),

                        const SizedBox(height: 16),

                        TextFormField(
                          initialValue: amount,

                          keyboardType: TextInputType.number,

                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(15),
                          ],

                          decoration: InputDecoration(
                            labelText:
                                account['account_kind'] == 'cash'
                                    ? 'Actual counted cash'
                                    : 'Actual statement balance',
                            prefixText: 'Rs. ',
                          ),

                          onChanged: (value) {
                            update(() => amount = value);
                          },

                          validator: (value) {
                            final number =
                                int.tryParse(value ?? '');

                            if (number == null || number < 0) {
                              return 'Enter a valid balance.';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 16),

                        if (difference != null)
                          Text(
                            difference == 0
                                ? 'Balanced'
                                : difference > 0
                                    ? 'Surplus: ${_money(difference)}'
                                    : 'Shortage: ${_money(difference.abs())}',
                            style: TextStyle(
                              color: difference == 0
                                  ? SchoolColors.green
                                  : SchoolColors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),

                        const SizedBox(height: 16),

                        TextFormField(
                          maxLines: 3,
                          maxLength: 500,

                          decoration: const InputDecoration(
                            labelText: 'Explanation / Notes',
                            alignLabelWithHint: true,
                          ),

                          onChanged: (value) {
                            note = value.trim();
                          },

                          validator: (value) {
                            if (difference != null &&
                                difference != 0 &&
                                (value ?? '').trim().length < 5) {
                              return 'Explain the balance difference.';
                            }

                            return null;
                          },
                        ),

                        if (action == 'close')
                          const Text(
                            'Closing will prevent further cash '
                            'entries for this business day.',
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),

                FilledButton(
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(dialogContext, true);
                    }
                  },
                  child: const Text('Confirm'),
                ),
              ],
            );
          },
        ),
      );

      if (confirmed != true || !mounted) return;

      final school =
          await Get.find<AuthController>().getActiveSchoolId();

      if (school != _school ||
          _client.auth.currentUser?.id != _user) {
        throw StateError('Account changed.');
      }

      await _client.rpc(
        'reconcile_school_account_v1',
        params: {
          'p_school_id': school,
          'p_account_id': account['account_id'],
          'p_action': action,
          'p_actual_pkr': int.parse(amount),
          'p_note': note.isEmpty ? null : note,
        },
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$title completed successfully.'),
        ),
      );

      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Operation could not be confirmed. '
              'Review the refreshed account history.',
            ),
          ),
        );

        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _accountCard(Map<String, dynamic> account) {
    final id = account['account_id'].toString();

    final cash = account['account_kind'] == 'cash';

    final session = _openSession(id);

    final closed = _closedToday(id);

    final action = cash
        ? session != null
            ? 'close'
            : 'open'
        : 'reconcile';

    final label = cash
        ? session != null
            ? 'Close Cash Day'
            : 'Open Cash Day'
        : 'Reconcile Account';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Icon(
                  cash
                      ? Icons.payments_outlined
                      : Icons.account_balance_outlined,
                  color: SchoolColors.blue,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    account['account_name'].toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Text(
              _money(
                account['current_balance_pkr'] as num,
              ),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 23,
                color: SchoolColors.ink,
              ),
            ),

            if (session != null) ...[
              const SizedBox(height: 10),

              Text(
                'Open session: ${session['business_date']}',
              ),

              Text(
                'Opening cash: ${_money(session['opening_actual_pkr'] as num)}',
              ),
            ],

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,

              child: FilledButton.icon(
                onPressed: !_active ||
                        _saving ||
                        _loading ||
                        closed
                    ? null
                    : () => _perform(account, action),

                icon: Icon(
                  closed
                      ? Icons.check_circle_outline
                      : Icons.fact_check_outlined,
                ),

                label: Text(
                  closed
                      ? cash
                          ? 'Cash Day Closed'
                          : 'Reconciled Today'
                      : label,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SchoolPage(
      title: 'Account Reconciliation',

      leading: const BackButton(),

      action: IconButton(
        onPressed: _loading || _saving ? null : _load,
        icon: const Icon(Icons.refresh),
      ),

      child: PageContent(
        title: 'Daily Reconciliation',
        subtitle: 'Cash closing and account verification',

        children: [
          if (_loading || _saving)
            const LinearProgressIndicator(),

          if (_error != null)
            Text(_error!),

          if (!_active && !_loading && _error == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Setup mode. Reconciliation will become '
                  'available after financial activation.',
                ),
              ),
            ),

          const SizedBox(height: 16),

          const SectionHeading('Financial accounts'),

          if (!_loading && _accounts.isEmpty)
            const Text('No financial accounts available.'),

          for (final account in _accounts)
            _accountCard(account),

          const SizedBox(height: 20),

          const SectionHeading('Reconciliation history'),

          if (!_loading && _history.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No reconciliation records available.',
                ),
              ),
            ),

          for (final row in _history)
            Card(
              child: ExpansionTile(
                leading: Icon(
                  row['status'] == 'closed'
                      ? Icons.lock_outline
                      : Icons.lock_open_outlined,
                  color: SchoolColors.blue,
                ),

                title: Text(
                  _accountName(
                    row['account_id'].toString(),
                  ),
                ),

                subtitle: Text(
                  '${row['business_date']} · ${row['status']}',
                ),

                children: [
                  ListTile(
                    title: const Text('Opening expected'),
                    trailing: Text(
                      _money(row['opening_expected_pkr'] as num),
                    ),
                  ),

                  ListTile(
                    title: const Text('Opening actual'),
                    trailing: Text(
                      _money(row['opening_actual_pkr'] as num),
                    ),
                  ),

                  if (row['opening_note'] != null)
                    ListTile(
                      title: const Text('Opening note'),
                      subtitle: Text(
                        row['opening_note'].toString(),
                      ),
                    ),

                  if (row['status'] == 'closed') ...[
                    ListTile(
                      title: const Text('Closing expected'),
                      trailing: Text(
                        _money(
                          row['closing_expected_pkr'] as num,
                        ),
                      ),
                    ),

                    ListTile(
                      title: const Text('Closing actual'),
                      trailing: Text(
                        _money(
                          row['closing_actual_pkr'] as num,
                        ),
                      ),
                    ),

                    ListTile(
                      title: const Text('Difference'),
                      trailing: Text(
                        _money(
                          row['closing_difference_pkr'] as num,
                        ),
                        style: TextStyle(
                          color:
                              row['closing_difference_pkr'] == 0
                                  ? SchoolColors.green
                                  : SchoolColors.red,
                        ),
                      ),
                    ),

                    if (row['closing_note'] != null)
                      ListTile(
                        title: const Text('Closing note'),
                        subtitle: Text(
                          row['closing_note'].toString(),
                        ),
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}