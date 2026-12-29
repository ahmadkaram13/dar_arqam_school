import 'design_foundation.dart';
import 'fund_transfer_dialog.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import '../services/school_access.dart';
import '../services/paged_rows.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class FinancialAccountsScreen extends StatefulWidget {
  const FinancialAccountsScreen({super.key});

  @override
  State<FinancialAccountsScreen> createState() =>
      _FinancialAccountsScreenState();
}

class _FinancialAccountsScreenState extends State<FinancialAccountsScreen> {
  final _client = SupabaseService.client;

  List<Map<String, dynamic>> _accounts = [];

  List<Map<String, dynamic>> _inactive = [];

  bool _loading = true;
  bool _locked = true;
  bool _editing = false;

  String? _schoolId;
  String? _userId;
  String? _error;

  static const accountTypes = {
    'cash': 'Cash in hand',
    'bank': 'Bank account',
    'jazzcash': 'JazzCash',
    'easypaisa': 'Easypaisa',
  };

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  String _money(int value) {
    return 'Rs. ${NumberFormat.decimalPattern('en').format(value)}';
  }

  int _total(String type) {
    return _accounts
        .where((row) => row['account_kind'] == type)
        .fold<int>(
          0,
          (sum, row) => sum + (row['current_balance_pkr'] as num).toInt(),
        );
  }

  int get _grandTotal {
    return _accounts.fold<int>(
      0,
      (sum, row) => sum + (row['current_balance_pkr'] as num).toInt(),
    );
  }

  IconData _accountIcon(String type) {
    switch (type) {
      case 'cash':
        return Icons.payments_outlined;

      case 'bank':
        return Icons.account_balance_outlined;

      case 'jazzcash':
      case 'easypaisa':
        return Icons.phone_android_rounded;

      default:
        return Icons.wallet_outlined;
    }
  }

  Future<void> _loadAccounts() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = _client.auth.currentUser;

      if (user == null) {
        throw StateError('Sign in required.');
      }

      final school = await Get.find<AuthController>().getActiveSchoolId();

      final settings = await _client
          .from('school_fund_settings')
          .select('tracking_started_at')
          .eq('school_id', school)
          .maybeSingle();

      final accounts = await fetchPagedRows<Map<String, dynamic>>((
        first,
        last,
      ) async {
        return await _client
            .from('school_fund_balances')
            .select(
              'id:account_id,account_name,account_kind,'
              'opening_balance_pkr,current_balance_pkr,'
              'total_credit_pkr,total_debit_pkr,is_active',
            )
            .eq('school_id', school)
            .order('account_kind')
            .order('account_name')
            .order('account_id')
            .range(first, last);
      });

      if (!mounted) return;

      if (_client.auth.currentUser?.id != user.id) {
        throw StateError('Account changed.');
      }

      setState(() {
        _accounts = accounts.where((a) => a['is_active'] == true).toList();
        _inactive = accounts.where((a) => a['is_active'] == false).toList();
        _schoolId = school;
        _userId = user.id;
        _locked = settings?['tracking_started_at'] != null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _accounts = [];
          _inactive = [];
          _schoolId = null;
          _userId = null;
          _locked = true;
          _error = 'Unable to load financial accounts.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openEditor({Map<String, dynamic>? existing}) async {
    if (_editing || _loading || _schoolId == null || _userId == null) {
      return;
    }

    final role = SchoolRoleScope.roleOf(context);

    if (!SchoolAccess.adminRoles.contains(role)) {
      return;
    }

    setState(() => _editing = true);

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _FinancialAccountEditor(
          schoolId: _schoolId!,
          userId: _userId!,
          existing: existing,
          tracking: _locked,
          accounts: [..._accounts, ..._inactive],
        ),
      );

      if (!mounted) return;

      if (saved == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Financial account saved successfully.'),
          ),
        );
      }

      await _loadAccounts();
    } finally {
      if (mounted) {
        setState(() => _editing = false);
      }
    }
  }

  bool get _admin =>
      SchoolAccess.adminRoles.contains(SchoolRoleScope.roleOf(context));

  Future<void> _changeStatus(Map<String, dynamic> row) async {
    if (!_admin || _editing || _loading || !_locked || _schoolId == null) {
      return;
    }
    final active = row['is_active'] == true;
    final label = active ? 'Deactivate' : 'Reactivate';
    final messenger = ScaffoldMessenger.of(context);
    if (active && (_accounts.length < 2 || row['current_balance_pkr'] != 0)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Keep one other account active and transfer any remaining funds first.',
          ),
        ),
      );
      return;
    }
    setState(() => _editing = true);
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('$label ${row['account_name']}?'),
          content: Text(
            active
                ? 'The account will disappear from transaction choices. Its statement and history will remain available.'
                : 'The account will be available for new transactions. No opening funds will be added.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(label),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      final school = await Get.find<AuthController>().getActiveSchoolId();
      if (!mounted ||
          school != _schoolId ||
          _client.auth.currentUser?.id != _userId) {
        return;
      }
      await _client.rpc(
        'manage_tracked_account_v1',
        params: {
          'p_school': school,
          'p_account': row['id'],
          'p_action': active ? 'deactivate' : 'reactivate',
          'p_expected_name': row['account_name'],
          'p_request': const Uuid().v4(),
        },
      );
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              active ? 'Account deactivated.' : 'Account reactivated.',
            ),
          ),
        );
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              e.code == 'P0001'
                  ? e.message
                  : 'Unable to change account status.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Refresh accounts to verify status.')),
        );
      }
    } finally {
      if (mounted) {
        await _loadAccounts();
        if (mounted) setState(() => _editing = false);
      }
    }
  }

  Future<void> _history() async {
    if (!_admin || _editing || _loading || _schoolId == null) return;
    setState(() => _editing = true);
    try {
      final result = await _client.rpc(
        'tracked_account_history_v1',
        params: {'p_school': _schoolId},
      );
      if (!mounted || _client.auth.currentUser?.id != _userId) return;
      final rows = List<Map<String, dynamic>>.from(result as List);
      const actions = {
        'create': 'Created',
        'rename': 'Renamed',
        'deactivate': 'Deactivated',
        'reactivate': 'Reactivated',
      };
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Recent account changes'),
          content: SizedBox(
            width: 460,
            height: MediaQuery.sizeOf(ctx).height * .5,
            child: rows.isEmpty
                ? const Text('No changes recorded since this update.')
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, index) {
                      final r = rows[index];
                      final time = DateTime.parse(r['occurred_at'] as String)
                          .toUtc()
                          .add(const Duration(hours: 5));
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          "${actions[r['action']]} • ${r['new_name']}",
                        ),
                        subtitle: Text(
                          [
                            if (r['action'] == 'rename')
                              "Previous name: ${r['old_name']}",
                            if (r['amount_pkr'] != null)
                              "Opening credit: ${_money((r['amount_pkr'] as num).toInt())}",
                            "${DateFormat('dd MMM yyyy, HH:mm').format(time)} PKT",
                            "User ID: ${r['actor']}",
                          ].join('\n'),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load account history.')),
        );
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _activateTracking() async {
    final school = _schoolId;
    final user = _userId;
    if (_loading ||
        _editing ||
        _locked ||
        school == null ||
        user == null ||
        _accounts.isEmpty ||
        !SchoolAccess.adminRoles.contains(SchoolRoleScope.roleOf(context))) {
      return;
    }
    final snapshot = {
      for (final row in _accounts)
        row['id'].toString(): {
          'name': row['account_name'],
          'kind': row['account_kind'],
          'opening': (row['opening_balance_pkr'] as num).toInt(),
        },
    };
    setState(() => _editing = true);
    try {
      var verified = false;
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, change) => AlertDialog(
            scrollable: true,
            title: const Text('Review opening balances'),
            content: SizedBox(
              width: 460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final row in _accounts)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(row['account_name'].toString()),
                      subtitle: Text(
                        accountTypes[row['account_kind']] ?? 'Account',
                      ),
                      trailing: Text(
                        _money((row['opening_balance_pkr'] as num).toInt()),
                      ),
                    ),
                  const Divider(),
                  Text(
                    'Total opening balance  ${_money(_grandTotal)}',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Verify the actual funds held in each account now. '
                    'Past receipts and expenses will not be posted again.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Activation locks existing opening balances. '
                    'Additional accounts can be created later. '
                    'This does not enable automatic billing.',
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: verified,
                    title: const Text(
                      'I verified all accounts and opening balances.',
                    ),
                    onChanged: (v) => change(() => verified = v == true),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Back'),
              ),
              FilledButton(
                onPressed: verified ? () => Navigator.pop(ctx, true) : null,
                child: const Text('Activate tracking'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || confirmed != true) return;
      final current = await Get.find<AuthController>().getActiveSchoolId();
      if (!mounted) return;
      if (current != school || _client.auth.currentUser?.id != user) {
        throw StateError('Account changed');
      }
      await _client.rpc(
        'activate_school_funds_v1',
        params: {
          'p_school_id': school,
          'p_expected_accounts': snapshot,
          'p_confirm': true,
        },
      );
      if (!mounted) return;
      await _loadAccounts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _locked && _error == null
                ? 'Financial tracking active. Return to the transaction and retry.'
                : 'Refresh accounts to verify tracking status.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      await _loadAccounts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _locked && _error == null
                ? 'Financial tracking is already active.'
                : 'Could not confirm activation. Check admin access and review the refreshed balances.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _openTransfer() async {
    if (_loading || _editing || _schoolId == null || _userId == null) {
      return;
    }

    if (_accounts.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create at least two financial accounts.'),
        ),
      );

      return;
    }

    setState(() => _editing = true);

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => FundTransferDialog(
          schoolId: _schoolId!,
          userId: _userId!,
          accounts: _accounts,
          trackingActive: _locked,
        ),
      );

      if (!mounted) return;

      if (saved == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transfer recorded successfully.')),
        );
      }

      await _loadAccounts();
    } finally {
      if (mounted) {
        setState(() => _editing = false);
      }
    }
  }

  Widget _balanceCard(String label, int amount, IconData icon, Color color) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),

            const SizedBox(height: 12),

            Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 6),

            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _money(amount),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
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
    final role = SchoolRoleScope.roleOf(context);

    final canManage =
        SchoolAccess.adminRoles.contains(role) &&
        !_loading &&
        !_editing &&
        _error == null;

    return SchoolPage(
      title: 'Financial Accounts',

      leading: const BackButton(),

      action: IconButton(
        tooltip: 'Refresh accounts',
        onPressed: _loading || _editing ? null : _loadAccounts,
        icon: const Icon(Icons.refresh),
      ),

      child: PageContent(
        title: 'Cash & Bank Management',
        subtitle: 'Manage school financial accounts',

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
                      onPressed: _loadAccounts,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),

          if (!_loading && _error == null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: SchoolColors.ink,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.account_balance_wallet_rounded,
                    color: SchoolColors.gold,
                    size: 34,
                  ),

                  const SizedBox(height: 14),

                  Text(
                    _locked ? 'TOTAL AVAILABLE FUNDS' : 'TOTAL OPENING BALANCE',
                    style: TextStyle(
                      color: SchoolColors.gold,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),

                  const SizedBox(height: 10),

                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _money(_grandTotal),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 31,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    '${_accounts.length} active accounts',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            LayoutBuilder(
              builder: (context, constraints) {
                final columns = SchoolLayout.columns(
                  context,
                  constraints.maxWidth,
                  minWidth: 164,
                );

                final width =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;

                final cards = [
                  _balanceCard(
                    'Cash in hand',
                    _total('cash'),
                    Icons.payments_outlined,
                    schoolInk(context, SchoolColors.green),
                  ),
                  _balanceCard(
                    'Bank balance',
                    _total('bank'),
                    Icons.account_balance_outlined,
                    schoolInk(context, SchoolColors.blue),
                  ),
                  _balanceCard(
                    'JazzCash',
                    _total('jazzcash'),
                    Icons.phone_android_rounded,
                    schoolInk(context, SchoolColors.red),
                  ),
                  _balanceCard(
                    'Easypaisa',
                    _total('easypaisa'),
                    Icons.phone_android_rounded,
                    schoolInk(context, SchoolColors.green),
                  ),
                ];

                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final card in cards)
                      SizedBox(width: width, child: card),
                  ],
                );
              },
            ),

            const SizedBox(height: 18),

            Card(
              child: ListTile(
                leading: Icon(
                  _locked ? Icons.lock_outline : Icons.settings_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(
                  _locked ? 'Financial tracking active' : 'Account setup mode',
                ),
                subtitle: Text(
                  _locked
                      ? 'Balances include recorded ledger transactions.'
                      : 'Add all accounts and verify opening balances. '
                            'An owner or admin must activate financial tracking.',
                ),
              ),
            ),

            const SizedBox(height: 16),

            if (canManage && !_locked && _accounts.isNotEmpty) ...[
              FilledButton.icon(
                onPressed: _activateTracking,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Activate financial tracking'),
              ),
              const SizedBox(height: 12),
            ],
            if (_locked) ...[
              OutlinedButton.icon(
                onPressed: _editing ? null : _openTransfer,
                icon: const Icon(Icons.swap_horiz_rounded),
                label: const Text('Transfer Funds'),
              ),
              const SizedBox(height: 12),
            ],

            if (canManage)
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 52,
                ),
                child: FilledButton.icon(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Financial Account'),
                ),
              ),

            const SizedBox(height: 20),

            if (canManage && _locked)
              OutlinedButton.icon(
                onPressed: _history,
                icon: const Icon(Icons.history),
                label: const Text('Account history'),
              ),
            if (_locked)
              Wrap(
                children: [
                  TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, '/fund-statements'),
                    child: const Text('Fund statements'),
                  ),
                  TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, '/account-reconciliation'),
                    child: const Text('Reconciliation'),
                  ),
                ],
              ),

            SectionHeading('Financial accounts (${_accounts.length})'),

            if (_accounts.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: Text('No financial accounts configured.'),
                  ),
                ),
              ),

            for (final account in _accounts)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),

                  leading: CircleAvatar(
                    backgroundColor: SchoolColors.blue.withValues(alpha: .10),
                    child: Icon(
                      _accountIcon(account['account_kind'].toString()),
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),

                  title: Text(
                    account['account_name'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),

                  subtitle: Text(
                    '${accountTypes[account['account_kind']]}\n'
                    '${_money((account['current_balance_pkr'] as num).toInt())}',
                  ),

                  isThreeLine: true,

                  trailing: !canManage
                      ? null
                      : !_locked
                      ? IconButton(
                          tooltip: 'Edit account',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _openEditor(existing: account),
                        )
                      : PopupMenuButton<String>(
                          tooltip: 'Manage account',
                          onSelected: (action) {
                            if (action == 'rename') {
                              _openEditor(existing: account);
                            } else {
                              _changeStatus(account);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'rename',
                              child: Text('Rename'),
                            ),
                            PopupMenuItem(
                              value: 'deactivate',
                              child: Text('Deactivate'),
                            ),
                          ],
                        ),
                ),
              ),
            if (_locked && _admin && _inactive.isNotEmpty) ...[
              SectionHeading('Inactive accounts (${_inactive.length})'),
              for (final account in _inactive)
                Card(
                  child: SchoolActionTile(
                    title: Text(account['account_name'].toString()),
                    subtitle: Text(
                      accountTypes[account['account_kind']] ?? 'Inactive',
                    ),
                    trailing: TextButton(
                      onPressed: canManage
                          ? () => _changeStatus(account)
                          : null,
                      child: const Text('Reactivate'),
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _FinancialAccountEditor extends StatefulWidget {
  const _FinancialAccountEditor({
    required this.schoolId,
    required this.userId,
    required this.accounts,
    required this.tracking,
    this.existing,
  });

  final String schoolId;
  final String userId;

  final bool tracking;
  final List<Map<String, dynamic>> accounts;
  final Map<String, dynamic>? existing;

  @override
  State<_FinancialAccountEditor> createState() =>
      _FinancialAccountEditorState();
}

class _FinancialAccountEditorState extends State<_FinancialAccountEditor> {
  final _form = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _balance = TextEditingController();

  late final String _accountId;
  final _requestId = const Uuid().v4();
  bool get _rename => widget.tracking && widget.existing != null;

  String _type = 'bank';

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    final row = widget.existing;

    _accountId = row?['id']?.toString() ?? const Uuid().v4();

    if (row != null) {
      _name.text = row['account_name'].toString();

      _balance.text = row['opening_balance_pkr'].toString();

      _type = row['account_kind'].toString();
    } else {
      _balance.text = '0';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) {
      return;
    }

    final name = _name.text.trim();
    final balance = int.parse(_balance.text.trim());

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final client = SupabaseService.client;

      final school = await Get.find<AuthController>().getActiveSchoolId();

      if (school != widget.schoolId ||
          client.auth.currentUser?.id != widget.userId) {
        throw StateError('Account changed.');
      }

      if (widget.tracking) {
        final creating = widget.existing == null;
        if (creating && balance > 0) {
          if (!mounted) return;
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              scrollable: true,
              title: const Text('Confirm opening funds'),
              content: Text(
                [
                  'Create $name and record Rs. ${NumberFormat.decimalPattern('en').format(balance)} as an opening credit.',
                  'Use only funds not already recorded in another school account. For existing funds, start at zero and use Transfer Funds.',
                  if (_type == 'cash') 'This opens today’s cash day with your verified count. The opening difference from zero is explained by the matching credit.',
                  'This entry stays in the ledger. You cannot edit the opening amount later.',
                ].join('\n\n'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Back'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(
                    _type == 'cash'
                        ? 'Create and open day'
                        : 'Create and credit',
                  ),
                ),
              ],
            ),
          );
          if (confirmed != true || !mounted) return;
        }
        if (client.auth.currentUser?.id != widget.userId) {
          throw StateError('Account changed.');
        }
        await client.rpc(
          'manage_tracked_account_v1',
          params: {
            'p_school': school,
            'p_account': _accountId,
            'p_request': _requestId,
            'p_action': creating ? 'create' : 'rename',
            'p_name': name,
            'p_kind': _type,
            'p_funds': creating ? balance : 0,
            'p_open_cash': creating && _type == 'cash' && balance > 0,
            if (!creating) 'p_expected_name': widget.existing!['account_name'],
          },
        );
      } else {
        await client.rpc(
          'save_fund_account_v1',
          params: {
            'p_account_id': _accountId,
            'p_school_id': widget.schoolId,
            'p_account_name': name,
            'p_account_kind': _type,
            'p_opening_balance_pkr': balance,
          },
        );
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.code == 'P0001'
              ? e.message
              : 'Unable to save. Refresh accounts and verify access.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Unable to save account. Check permissions, '
              'duplicate names and setup status.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,

      child: AlertDialog(
        title: Text(
          widget.existing == null
              ? 'Add Financial Account'
              : _rename
              ? 'Rename account'
              : 'Edit Financial Account',
        ),

        content: SizedBox(
          width: 420,

          child: SingleChildScrollView(
            child: Form(
              key: _form,

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  if (!_rename)
                    DropdownButtonFormField<String>(
                      initialValue: _type,

                      isExpanded: true,

                      decoration: const InputDecoration(
                        labelText: 'Account type',
                        prefixIcon: Icon(Icons.account_balance_outlined),
                      ),

                      items: _FinancialAccountsScreenState.accountTypes.entries
                          .map((entry) {
                            return DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            );
                          })
                          .toList(),

                      onChanged: _saving
                          ? null
                          : (value) {
                              setState(() {
                                _type = value!;
                              });
                            },

                      validator: (value) {
                        if (value == 'cash') {
                          final duplicate = widget.accounts.any(
                            (row) =>
                                row['account_kind'] == 'cash' &&
                                row['id'] != _accountId,
                          );

                          if (duplicate) {
                            return 'Cash account already exists.';
                          }
                        }

                        return null;
                      },
                    ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 80,

                    decoration: const InputDecoration(
                      labelText: 'Account name',
                      prefixIcon: Icon(Icons.edit_outlined),
                    ),

                    validator: (value) {
                      final text = value?.trim() ?? '';

                      if (text.isEmpty) {
                        return 'Enter an account name.';
                      }

                      final duplicate = widget.accounts.any(
                        (row) =>
                            row['account_name']
                                    .toString()
                                    .trim()
                                    .toLowerCase() ==
                                text.toLowerCase() &&
                            row['id'] != _accountId,
                      );

                      if (duplicate) {
                        return 'Account name already exists.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  if (!_rename)
                    TextFormField(
                      controller: _balance,
                      enabled: !_saving,

                      keyboardType: TextInputType.number,

                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(15),
                      ],

                      decoration: InputDecoration(
                        labelText: widget.tracking
                            ? 'Opening funds'
                            : 'Opening balance',
                        prefixText: 'Rs. ',
                      ),

                      validator: (value) {
                        final amount = int.tryParse(value ?? '');

                        if (amount == null || amount < 0) {
                          return 'Enter a valid opening balance.';
                        }

                        return null;
                      },
                    ),

                  const SizedBox(height: 16),

                  Text(
                    _rename
                        ? 'Only the name will change. Balances and transaction history are preserved.'
                        : widget.tracking
                        ? 'Enter only new funds in PKR. Enter zero to transfer money from another school account later.'
                        : 'Enter the verified opening balance in whole Pakistani rupees.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: SchoolColors.red),
                    ),
                  ],

                  if (_saving) const SchoolProgress.line(),
                ],
              ),
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),

          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving...' : 'Save Account'),
          ),
        ],
      ),
    );
  }
}
