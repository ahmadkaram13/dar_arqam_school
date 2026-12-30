import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../controllers/auth_controller.dart';
import '../services/paged_rows.dart';
import '../services/supabase_service.dart';
import 'school_finance.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class FundStatementScreen extends StatefulWidget {
  const FundStatementScreen({super.key});

  @override
  State<FundStatementScreen> createState() => _FundStatementScreenState();
}

class _FundStatementScreenState extends State<FundStatementScreen> {
  final _client = SupabaseService.client;

  final _dateFormat = DateFormat('dd MMM yyyy');

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _entries = [];

  String? _schoolId;
  String? _accountId;
  String? _error;

  String _filter = 'all';

  DateTimeRange? _range;

  bool _loading = true;
  bool _printing = false;
  bool _tracking = false;

  int _opening = 0;
  int _credits = 0;
  int _debits = 0;
  int _closing = 0;

  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int _amount(dynamic value) {
    final parsed = int.tryParse(value.toString());

    if (parsed == null) {
      throw const FormatException('Invalid monetary value.');
    }

    return parsed;
  }

  String _money(int value) {
    return SchoolFinance.pkr(value);
  }

  String _sqlDate(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  String get _accountName {
    if (_accountId == null) return 'All accounts';

    for (final account in _accounts) {
      if (account['id'] == _accountId) {
        return account['account_name'].toString();
      }
    }

    return 'Selected account';
  }

  String get _period {
    if (_range == null) return 'All recorded dates';

    return '${_dateFormat.format(_range!.start)}'
        ' - ${_dateFormat.format(_range!.end)}';
  }

  String _type(String value) {
    const types = {
      'fee_collection': 'Fee collection',
      'expense': 'Expense',
      'refund': 'Refund',
      'payment_correction': 'Payment correction',
      'transfer_in': 'Transfer received',
      'transfer_out': 'Transfer sent',
      'adjustment_credit': 'Credit adjustment',
      'adjustment_debit': 'Debit adjustment',
    };

    return types[value] ?? value.replaceAll('_', ' ');
  }

  Future<void> _load() async {
    final request = ++_request;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final userId = _client.auth.currentUser?.id;

      if (userId == null) {
        throw StateError('Authentication required.');
      }

      final schoolId = await Get.find<AuthController>().getActiveSchoolId();

      if (schoolId.isEmpty) {
        throw StateError('School unavailable.');
      }

      final accounts = await fetchPagedRows<Map<String, dynamic>>(
        (first, last) async => await _client
            .from('school_fund_accounts')
            .select('id,account_name,account_kind,is_active')
            .eq('school_id', schoolId)
            .order('account_name')
            .order('id')
            .range(first, last),
      );

      final accountId = accounts.any((account) => account['id'] == _accountId)
          ? _accountId
          : null;

      final response = await _client.rpc(
        'get_fund_statement_v1',
        params: {
          'p_school_id': schoolId,
          'p_account_id': accountId,
          'p_start_date': _range == null ? null : _sqlDate(_range!.start),
          'p_end_date': _range == null ? null : _sqlDate(_range!.end),
        },
      );

      final data = Map<String, dynamic>.from(response as Map);

      final rows = (data['transactions'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

      final opening = _amount(data['opening_balance_pkr']);
      final credits = _amount(data['total_credit_pkr']);
      final debits = _amount(data['total_debit_pkr']);
      final closing = _amount(data['closing_balance_pkr']);

      if (opening + credits - debits != closing) {
        throw StateError('Statement balance mismatch.');
      }

      if (rows.length != _amount(data['entry_count'])) {
        throw StateError('Incomplete statement.');
      }

      if (!mounted || request != _request) return;

      if (_client.auth.currentUser?.id != userId) {
        throw StateError('Session changed.');
      }

      setState(() {
        _schoolId = schoolId;
        _accounts = accounts;
        _accountId = accountId;
        _entries = rows;

        _opening = opening;
        _credits = credits;
        _debits = debits;
        _closing = closing;

        _tracking = data['tracking_started_at'] != null;
      });
    } catch (error) {
      if (!mounted || request != _request) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  List<Map<String, dynamic>> get _visibleEntries {
    return _entries.where((entry) {
      final type = entry['transaction_type'];

      switch (_filter) {
        case 'credit':
          return entry['direction'] == 'credit';

        case 'debit':
          return entry['direction'] == 'debit';

        case 'transfer':
          return type == 'transfer_in' || type == 'transfer_out';

        case 'fee':
          return type == 'fee_collection';

        case 'expense':
          return type == 'expense';

        case 'refund':
          return type == 'refund' || type == 'payment_correction';

        default:
          return true;
      }
    }).toList();
  }

  Future<void> _selectDates() async {
    final now = DateTime.now();

    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
    );

    if (selected == null || !mounted) return;

    setState(() => _range = selected);

    await _load();
  }

  Widget _summaryCard(String title, int amount, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withAlpha(14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _money(amount),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850
            ? 4
            : constraints.maxWidth >= 300
            ? 2
            : 1;

        final width = (constraints.maxWidth - (12 * (columns - 1))) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: width,
              child: _summaryCard(
                'Opening balance',
                _opening,
                SchoolColors.blue,
                Icons.account_balance_wallet_outlined,
              ),
            ),
            SizedBox(
              width: width,
              child: _summaryCard(
                'Total credits',
                _credits,
                schoolInk(context, SchoolColors.green),
                Icons.south_west,
              ),
            ),
            SizedBox(
              width: width,
              child: _summaryCard(
                'Total debits',
                _debits,
                schoolInk(context, SchoolColors.red),
                Icons.north_east,
              ),
            ),
            SizedBox(
              width: width,
              child: _summaryCard(
                'Closing balance',
                _closing,
                SchoolColors.blue,
                Icons.account_balance_outlined,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _transactionCard(Map<String, dynamic> row) {
    final credit = row['direction'] == 'credit';

    final color = credit
        ? schoolInk(context, SchoolColors.green)
        : schoolInk(context, SchoolColors.red);

    final amount = _amount(row['amount_pkr']);

    final balance = _amount(row['running_balance_pkr']);

    final description = (row['description'] ?? '').toString().trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withAlpha(24),
                  child: Icon(
                    credit ? Icons.south_west : Icons.north_east,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _type(row['transaction_type'].toString()),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${credit ? '+' : '-'} ${_money(amount)}',
              style: TextStyle(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text('Account: ${row['account_name']}'),
            Text('Date: ${row['created_at']} PKT'),
            if (description.isNotEmpty) Text('Description: $description'),
            const Divider(height: 24),
            Text(
              'Running balance: ${_money(balance)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            SelectableText(
              'Entry ID: ${row['id']}',
              style: const TextStyle(fontSize: 11),
            ),
            if (row['source_id'] != null)
              SelectableText(
                'Reference: ${row['source_id']}',
                style: const TextStyle(fontSize: 11),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _printStatement() async {
    if (_printing ||
        _loading ||
        _error != null ||
        _schoolId == null ||
        !_tracking) {
      return;
    }

    setState(() => _printing = true);

    try {
      final pdf = pw.Document();

      final entries = List<Map<String, dynamic>>.from(_entries);

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          maxPages: 500,
          margin: const pw.EdgeInsets.all(30),
          header: (context) => pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(16),
            color: PdfColor.fromHex('#174A8B'),
            child: pw.Text(
              'DAR-E-ARQAM SCHOOL',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 21,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          footer: (context) => pw.Padding(
            padding: const pw.EdgeInsets.only(top: 12),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('School financial ledger | PKR'),
                pw.Text(
                  'Page ${context.pageNumber}'
                  ' of ${context.pagesCount}',
                ),
              ],
            ),
          ),
          build: (context) => [
            pw.SizedBox(height: 16),
            pw.Text(
              'ACCOUNT STATEMENT',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.Text('Account: $_accountName'),
            pw.Text('Period: $_period'),
            pw.Text('Time zone: Asia/Karachi'),
            pw.SizedBox(height: 12),
            pw.Text('Opening balance: PKR $_opening'),
            pw.Text('Total credits: PKR $_credits'),
            pw.Text('Total debits: PKR $_debits'),
            pw.Text(
              'Closing balance: PKR $_closing',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 18),
            if (entries.isEmpty)
              pw.Text('No transactions recorded.')
            else
              pw.TableHelper.fromTextArray(
                headers: [
                  'Date',
                  'Account',
                  'Transaction',
                  'Credit',
                  'Debit',
                  'Balance',
                ],
                data: entries.map((row) {
                  final credit = row['direction'] == 'credit';

                  return [
                    row['created_at'].toString(),
                    row['account_name'].toString(),
                    _type(row['transaction_type'].toString()),
                    credit ? row['amount_pkr'].toString() : '-',
                    credit ? '-' : row['amount_pkr'].toString(),
                    row['running_balance_pkr'].toString(),
                  ];
                }).toList(),
                headerDecoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#174A8B'),
                ),
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 10,
                ),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellPadding: const pw.EdgeInsets.all(5),
              ),
            pw.SizedBox(height: 24),
            pw.Text(
              'This statement reflects transactions '
              'recorded in the school ledger.',
            ),
          ],
        ),
      );

      final bytes = await pdf.save();

      await Printing.layoutPdf(
        name: 'Dar-e-Arqam Account Statement',
        onLayout: (_) async => bytes,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to print statement: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _printing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolPage(
      title: 'Account statements',
      action: IconButton(
        tooltip: 'Refresh statement',
        onPressed: _loading || _printing ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
      child: _loading
          ? const Center(child: SchoolProgress())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 42,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    const Text('Unable to load statement.'),
                    const SizedBox(height: 8),
                    SelectableText(_error!),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : _content(),
    );
  }

  Widget _content() {
    final visible = _visibleEntries;

    return PageContent(
      title: 'Financial statements',
      subtitle: 'Account balances and transaction history',
      children: [
        if (!_tracking) ...[
          const Card(
            color: Color(0xFFFFF3CD),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Financial tracking is inactive. '
                'Opening balances are shown for setup. '
                'Statement printing will become available '
                'after activation.',
                style: TextStyle(color: Color(0xFF735500)),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        DropdownButtonFormField<String>(
          itemHeight: null,
          menuMaxHeight: 360,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          isDense: false,
          key: ValueKey(_accountId),
          initialValue: _accountId ?? 'all',
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Financial account',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.account_balance),
          ),
          items: [
            const DropdownMenuItem(value: 'all', child: Text('All accounts')),
            for (final account in _accounts)
              DropdownMenuItem(
                value: account['id'].toString(),
                child: Text(
                  '${account['account_name']}'
                  '${account['is_active'] == false ? ' (Inactive)' : ''}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _printing
              ? null
              : (value) {
                  if (value == null) return;

                  setState(() {
                    _accountId = value == 'all' ? null : value;
                  });

                  _load();
                },
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _printing ? null : _selectDates,
              icon: const Icon(Icons.date_range),
              label: Text(_period),
            ),
            if (_range != null)
              TextButton(
                onPressed: _printing
                    ? null
                    : () {
                        setState(() => _range = null);
                        _load();
                      },
                child: const Text('Clear dates'),
              ),
            FilledButton.icon(
              onPressed: _printing || !_tracking ? null : _printStatement,
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(
                _printing ? 'Preparing PDF...' : 'Print full statement',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _summary(),
        const SizedBox(height: 22),
        const Text(
          'Transaction history',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
        const SizedBox(height: 18),
        DropdownButtonFormField<String>(
          itemHeight: null,
          menuMaxHeight: 360,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          isDense: false,
          isExpanded: true,
          initialValue: _filter,
          decoration: const InputDecoration(
            labelText: 'Transaction type',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.filter_alt_outlined),
          ),
          items: const [
            DropdownMenuItem(value: 'all', child: Text('All transactions')),
            DropdownMenuItem(value: 'credit', child: Text('Credits')),
            DropdownMenuItem(value: 'debit', child: Text('Debits')),
            DropdownMenuItem(
              value: 'transfer',
              child: Text('Internal transfers'),
            ),
            DropdownMenuItem(value: 'fee', child: Text('Fee collections')),
            DropdownMenuItem(value: 'expense', child: Text('Expenses')),
            DropdownMenuItem(
              value: 'refund',
              child: Text('Refunds and corrections'),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;

            setState(() => _filter = value);
          },
        ),
        const SizedBox(height: 12),
        Text(
          'Showing ${visible.length} of '
          '${_entries.length} transactions',
        ),
        const SizedBox(height: 5),
        const Text(
          'Totals, running balances and PDF statements '
          'include all transaction types in the selected '
          'account and date range.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 16),
        if (visible.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: Text('No matching transactions.')),
            ),
          ),
        for (final row in visible.reversed) _transactionCard(row),
      ],
    );
  }
}
