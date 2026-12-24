import 'fund_transfer_dialog.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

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
            .eq('is_active', true)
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
        _accounts = accounts;
        _schoolId = school;
        _userId = user.id;
        _locked = settings?['tracking_started_at'] != null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _accounts = [];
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
    if (_editing ||
        _loading ||
        _locked ||
        _schoolId == null ||
        _userId == null) {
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
          accounts: _accounts,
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
              style: const TextStyle(color: SchoolColors.muted, fontSize: 13),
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
        !_locked &&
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
          if (_loading) const LinearProgressIndicator(),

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
                final columns = constraints.maxWidth >= 800 ? 4 : 2;

                final width =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;

                final cards = [
                  _balanceCard(
                    'Cash in hand',
                    _total('cash'),
                    Icons.payments_outlined,
                    SchoolColors.green,
                  ),
                  _balanceCard(
                    'Bank balance',
                    _total('bank'),
                    Icons.account_balance_outlined,
                    SchoolColors.blue,
                  ),
                  _balanceCard(
                    'JazzCash',
                    _total('jazzcash'),
                    Icons.phone_android_rounded,
                    const Color(0xFFC62828),
                  ),
                  _balanceCard(
                    'Easypaisa',
                    _total('easypaisa'),
                    Icons.phone_android_rounded,
                    const Color(0xFF00875A),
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
                  color: SchoolColors.blue,
                ),
                title: Text(
                  _locked ? 'Financial tracking active' : 'Account setup mode',
                ),
                subtitle: Text(
                  _locked
                      ? 'Balances include recorded ledger transactions.'
                      : 'These figures represent opening balances only.',
                ),
              ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _loading || _editing ? null : _openTransfer,
                icon: const Icon(Icons.swap_horiz_rounded),
                label: const Text('Transfer Funds'),
              ),
            ),

            const SizedBox(height: 12),

            if (canManage)
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Financial Account'),
                ),
              ),

            const SizedBox(height: 20),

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
                      color: SchoolColors.blue,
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

                  trailing: canManage
                      ? IconButton(
                          tooltip: 'Edit account',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _openEditor(existing: account),
                        )
                      : null,
                ),
              ),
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
    this.existing,
  });

  final String schoolId;
  final String userId;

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

      if (mounted) {
        Navigator.pop(context, true);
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

                  TextFormField(
                    controller: _balance,
                    enabled: !_saving,

                    keyboardType: TextInputType.number,

                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(15),
                    ],

                    decoration: const InputDecoration(
                      labelText: 'Opening balance',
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

                  const Text(
                    'Enter the verified opening balance '
                    'in whole Pakistani rupees.',
                    style: TextStyle(color: SchoolColors.muted, fontSize: 12),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: SchoolColors.red),
                    ),
                  ],

                  if (_saving) const LinearProgressIndicator(),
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
