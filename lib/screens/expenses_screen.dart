import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _client = SupabaseService.client;
  List<Map<String, dynamic>> _rows = [];
  bool _busy = true;
  String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (mounted) setState(() { _busy = true; _error = null; });
    try {
      final school = await Get.find<AuthController>().getActiveSchoolId();
      final rows = await _client.from('expenses').select().eq('school_id', school).order('expense_date', ascending: false).order('created_at', ascending: false);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to load expenses. Check connection and account permissions.');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _add() async {
    final description = TextEditingController();
    final amount = TextEditingController();
    final reference = TextEditingController();
    String category = 'Academic', method = 'cash';
    final form = GlobalKey<FormState>();
    final result = await showDialog<Map<String, dynamic>>(context: context, builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
      title: const Text('Record expense'),
      content: SingleChildScrollView(child: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: description, decoration: const InputDecoration(labelText: 'Description'), validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null),
        TextFormField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (PKR)'), validator: (v) { final n = int.tryParse(v ?? ''); return n == null || n <= 0 ? 'Enter a positive whole rupee amount' : null; }),
        DropdownButtonFormField<String>(initialValue: category, decoration: const InputDecoration(labelText: 'Category'), items: ['Academic','Utilities','Transport','Facilities','Salaries','Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => update(() => category = v ?? category)),
        DropdownButtonFormField<String>(initialValue: method, decoration: const InputDecoration(labelText: 'Payment method'), items: ['cash','bank','other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => update(() => method = v ?? method)),
        TextFormField(controller: reference, decoration: const InputDecoration(labelText: 'Reference (optional)')),
      ]))), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(context, <String,dynamic>{'description': description.text.trim(), 'amount_pkr': int.parse(amount.text), 'category': category, 'payment_method': method, 'reference': reference.text.trim().isEmpty ? null : reference.text.trim(), 'idempotency_key': const Uuid().v4()}); }, child: const Text('Save'))],
    )));
    // Controllers belong to the closed dialog; let its exit animation finish.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    description.dispose(); amount.dispose(); reference.dispose();
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final school = await Get.find<AuthController>().getActiveSchoolId();
      final user = _client.auth.currentUser;
      if (user == null) throw StateError('Sign in required');
      await _client.rpc('create_expense', params: {'p_school_id': school, 'p_category': result['category'], 'p_description': result['description'], 'p_amount_pkr': result['amount_pkr'], 'p_expense_date': DateTime.now().toIso8601String().substring(0,10), 'p_payment_method': result['payment_method'], 'p_reference': result['reference'], 'p_idempotency_key': result['idempotency_key']});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Expense saved to Supabase.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Save could not be confirmed. Refresh before retrying to avoid duplicates.')));
    } finally { if (mounted) await _load(); }
  }
  @override
  Widget build(BuildContext context) {
    final total = _rows.fold<int>(0, (sum, r) => sum + (r['amount_pkr'] as num).toInt());
    return SchoolPage(title: 'Expenses', action: IconButton(onPressed: _busy ? null : _add, icon: const Icon(Icons.add)), child: PageContent(title: 'School expenses', subtitle: 'Supabase records · Online', children: [
      if (_busy) const LinearProgressIndicator(),
      if (_error != null) Text(_error!),
      TextButton.icon(onPressed: _busy ? null : _load, icon: const Icon(Icons.refresh), label: const Text('Refresh')),
      MetricTile(label: 'Recorded expenses', value: 'PKR $total', note: '${_rows.length} transactions loaded', accent: SchoolColors.blue),
      const SizedBox(height: 16),
      if (!_busy && _error == null && _rows.isEmpty) const Text('No cloud expenses yet.'),
      for (final r in _rows) Card(child: ListTile(title: Text(r['description'].toString()), subtitle: Text('${r['category']} · ${r['expense_date']} · ${r['payment_method']}'), trailing: Text('PKR ${r['amount_pkr']}'))),
    ]));
  }
}
