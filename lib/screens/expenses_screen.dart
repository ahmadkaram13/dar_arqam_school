import 'finance_widgets.dart';
import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../services/financial_account_picker.dart';
import 'expense_receipts_dialog.dart';
import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import '../services/paged_rows.dart';
import 'school_shell.dart';
import 'school_theme.dart';

const defaultExpenseCategories = [
  'Salary Expense',
  'Stationery Expense',
  'Tea Expense',
  'Miscellaneous Expense',
  'Other',
];

DateTime _today() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 5));
  return DateTime(now.year, now.month, now.day);
}

String _pkr(num amount) =>
    'Rs. ${NumberFormat.decimalPattern('en').format(amount)}';

String _dateKey(DateTime date) => date.toIso8601String().split('T').first;

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _client = SupabaseService.client;

  List<Map<String, dynamic>> _rows = [];

  bool _loading = true;
  bool _openingEditor = false;
  bool _allMonths = false;

  String? _error;
  String? _schoolId;
  String? _userId;
  String? _selectedCategory;

  DateTime _month = _today();

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<String> get _categories {
    final categories = <String, String>{};

    for (final category in defaultExpenseCategories) {
      categories[category.toLowerCase()] = category;
    }

    for (final row in _rows) {
      final category = row['category'].toString().trim();

      if (category.isNotEmpty) {
        categories.putIfAbsent(category.toLowerCase(), () => category);
      }
    }

    return categories.values.toList();
  }

  List<Map<String, dynamic>> get _visibleRows {
    final monthKey = _dateKey(_month).substring(0, 7);

    return _rows.where((row) {
      final date = row['expense_date'].toString();
      final category = row['category'].toString();

      final matchesMonth = _allMonths || date.startsWith(monthKey);

      final matchesCategory =
          _selectedCategory == null ||
          category.toLowerCase() == _selectedCategory!.toLowerCase();

      return matchesMonth && matchesCategory;
    }).toList();
  }

  Future<void> _load() async {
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

      final rows = await fetchPagedRows<Map<String, dynamic>>((
        first,
        last,
      ) async {
        return await _client
            .from('expenses')
            .select(
              'id,category,description,amount_pkr,'
              'expense_date,payment_method,reference,created_at',
            )
            .eq('school_id', school)
            .order('expense_date', ascending: false)
            .order('created_at', ascending: false)
            .order('id')
            .range(first, last);
      });

      if (!mounted) return;

      if (_client.auth.currentUser?.id != userId) {
        throw StateError('Account changed.');
      }

      setState(() {
        _rows = rows;
        _schoolId = school;
        _userId = userId;

        if (!_categories.contains(_selectedCategory)) {
          _selectedCategory = null;
        }
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _rows = [];
        _schoolId = null;
        _userId = null;
        _error = 'Unable to load expenses. Please retry.';
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _addExpense() async {
    if (_openingEditor || _loading || _schoolId == null || _userId == null) {
      return;
    }

    setState(() => _openingEditor = true);

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ExpenseEditor(
          schoolId: _schoolId!,
          userId: _userId!,
          categories: _categories,
        ),
      );

      if (!mounted) return;

      if (saved == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Expense recorded successfully.')),
        );
      }

      await _load();
    } finally {
      if (mounted) {
        setState(() => _openingEditor = false);
      }
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);

      _allMonths = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _visibleRows;

    final total = rows.fold<int>(
      0,
      (sum, row) => sum + (row['amount_pkr'] as num).toInt(),
    );

    final totals = <String, int>{};
    final names = <String, String>{};
    for (final row in rows) {
      final category = row['category'].toString();
      final key = category.toLowerCase();
      names.putIfAbsent(key, () => category);
      totals[key] = (totals[key] ?? 0) + (row['amount_pkr'] as num).toInt();
    }
    final categories = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final now = _today();

    final isCurrentMonth = _month.year == now.year && _month.month == now.month;

    final canAdd = !_loading && !_openingEditor && _schoolId != null;

    return SchoolPage(
      title: 'Expenses',
      leading: const BackButton(),
      child: PageContent(
        title: 'School Expenses',
        subtitle: 'Manage and track school expenditure',
        children: [
          if (_loading) const SchoolProgress.line(),

          if (_error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(_error!),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            ),

          if (!_loading && _error == null)
            FinanceSummary(
              icon: Icons.receipt_long_outlined,
              title: _selectedCategory ?? 'All expense categories',
              amount: _pkr(total),
              note: '${_allMonths ? 'All months' : MaterialLocalizations.of(context).formatMonthYear(_month)} · '
                  '${rows.length} transactions',
            ),
          if (!_loading && _error == null && categories.length > 1)
            Card(
              child: ExpansionTile(
                title: const Text('Spending by category'),
                childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                children: [
                  for (final item in categories) ...[
                    MoneyLine(names[item.key]!, _pkr(item.value)),
                    if (total > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 2, 10, 12),
                        child: LinearProgressIndicator(
                          value: (item.value / total).clamp(0.0, 1.0).toDouble(),
                          semanticsLabel: names[item.key],
                        ),
                      ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 16),

          FilledButton.icon(
            onPressed: canAdd ? _addExpense : null,
            icon: const Icon(Icons.add),
            label: const Text('Record Expense'),
          ),

          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: _loading ? null : () => _changeMonth(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          _allMonths
                              ? 'All months'
                              : MaterialLocalizations.of(context).formatMonthYear(_month),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        onPressed: _loading || isCurrentMonth
                            ? null
                            : () => _changeMonth(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),

                  FilterChip(
                    label: const Text('Show all months'),
                    selected: _allMonths,
                    onSelected: (value) {
                      setState(() => _allMonths = value);
                    },
                  ),

                  const SizedBox(height: 12),

                  DropdownButton<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isExpanded: true,
                    value: _selectedCategory,
                    hint: const Text('All categories'),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('All categories'),
                      ),
                      for (final category in _categories)
                        DropdownMenuItem(
                          value: category,
                          child: Text(category, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedCategory = value;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          SectionHeading(
            'Expense history',
            trailing: IconButton(
              tooltip: 'Refresh expenses',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ),

          if (!_loading && _error == null && rows.isEmpty)
            SchoolNotice(
              _rows.isEmpty ? 'No expenses recorded yet.' : 'No expenses match this period or category.',
              icon: Icons.receipt_long_outlined,
              clearFilters: _rows.isEmpty ? null : () => setState(() {
                _selectedCategory = null;
                _allMonths = true;
              }),
            ),

          if (!_loading && _error == null)
            for (final row in rows)
              Card(
                child: Column(
                  children: [
                    FinanceEntry(
                      icon: Icons.receipt_long_outlined,
                      title: row['category'].toString(),
                      detail: '${row['description']}\n'
                          '${row['expense_date']} · ${row['payment_method']}',
                      label: 'Expense',
                      amount: _pkr(row['amount_pkr'] as num),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: const Text('Manage Receipts'),
                          onPressed: _schoolId == null || _userId == null
                              ? null
                              : () {
                                  showDialog(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (_) => ExpenseReceiptsDialog(
                                      schoolId: _schoolId!,
                                      expenseId: row['id'].toString(),
                                      userId: _userId!,
                                    ),
                                  );
                                },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _ExpenseEditor extends StatefulWidget {
  const _ExpenseEditor({
    required this.schoolId,
    required this.userId,
    required this.categories,
  });

  final String schoolId;
  final String userId;
  final List<String> categories;

  @override
  State<_ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends State<_ExpenseEditor> {
  final _form = GlobalKey<FormState>();

  final _description = TextEditingController();
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _customCategory = TextEditingController();

  final _operationKey = const Uuid().v4();

  static const _customOption = '__custom_category__';

  String _category = 'Salary Expense';
  String? _selectedAccountId;

  DateTime _expenseDate = _today();

  bool _saving = false;
  bool _attempted = false;

  String? _error;

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    _reference.dispose();
    _customCategory.dispose();

    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2000),
      lastDate: _today(),
    );

    if (date != null && mounted) {
      setState(() => _expenseDate = date);
    }
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) {
      return;
    }

    String category = _category == _customOption
        ? _customCategory.text.trim()
        : _category;

    for (final existing in widget.categories) {
      if (existing.toLowerCase() == category.toLowerCase()) {
        category = existing;
        break;
      }
    }

    final amount = int.parse(_amount.text.trim());

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      _selectedAccountId ??= await FinancialAccountPicker.select(
        context,
        title: 'Select Paying Account',
        amount: amount,
        isDebit: true,
      );

      if (_selectedAccountId == null || !mounted) {
        return;
      }

      final client = SupabaseService.client;

      final school = await Get.find<AuthController>().getActiveSchoolId();

      if (client.auth.currentUser?.id != widget.userId ||
          school != widget.schoolId) {
        throw StateError('School account changed.');
      }

      if (!mounted) return;

      setState(() {
        _attempted = true;
      });

      await client.rpc(
        'create_expense_v2',
        params: {
          'p_school_id': widget.schoolId,
          'p_account_id': _selectedAccountId,
          'p_category': category,
          'p_description': _description.text.trim(),
          'p_amount_pkr': amount,
          'p_expense_date': _dateKey(_expenseDate),
          'p_reference': _reference.text.trim().isEmpty
              ? null
              : _reference.text.trim(),
          'p_idempotency_key': _operationKey,
        },
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Expense could not be confirmed. '
              'Check account balance and transaction history '
              'before retrying.';
          if (!_attempted) {
            _selectedAccountId = null;
          }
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
      canPop: !_saving && !_attempted,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        title: const Text('Record Expense'),

        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Expense category',
                    ),
                    items: [
                      for (final category in widget.categories)
                        if (category != _customOption)
                          DropdownMenuItem(
                            value: category,
                            child: Text(category, overflow: TextOverflow.ellipsis),
                          ),

                      const DropdownMenuItem(
                        value: _customOption,
                        child: Text('+ Custom category'),
                      ),
                    ],
                    onChanged: _attempted
                        ? null
                        : (value) {
                            setState(() {
                              _category = value!;
                            });
                          },
                  ),

                  if (_category == _customOption) ...[
                    const SizedBox(height: 18),
                    TextFormField(
                      enabled: !_attempted,
                      controller: _customCategory,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: 'New category name',
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Enter a category'
                          : null,
                    ),
                  ],

                  const SizedBox(height: 18),

                  TextFormField(
                    enabled: !_attempted,
                    controller: _description,
                    maxLength: 250,
                    decoration: const InputDecoration(
                      labelText: 'Expense description',
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Enter the expense description'
                        : null,
                  ),
                  const SizedBox(height: 18),

                  TextFormField(
                    enabled: !_attempted,
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(15),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      prefixText: 'Rs. ',
                    ),
                    validator: (value) {
                      final amount = int.tryParse(value ?? '');

                      if (amount == null || amount <= 0) {
                        return 'Enter a positive amount';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  OutlinedButton.icon(
                    onPressed: _attempted ? null : _pickDate,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(MaterialLocalizations.of(context).formatMediumDate(_expenseDate)),
                  ),

                  const SizedBox(height: 12),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text('Payment account'),
                    subtitle: Text(
                      'Select the paying account when saving this expense.',
                    ),
                  ),

                  const SizedBox(height: 18),

                  TextFormField(
                    enabled: !_attempted,
                    controller: _reference,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Reference (optional)',
                    ),
                  ),

                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),

                  if (_saving) const SchoolProgress.line(),
                ],
              ),
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: Text(_attempted ? 'Close and refresh' : 'Cancel'),
          ),

          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving
                  ? 'Saving...'
                  : _attempted
                  ? 'Retry'
                  : 'Save Expense',
            ),
          ),
        ],
      ),
    );
  }
}
