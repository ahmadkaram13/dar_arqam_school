import 'package:material_ui/material_ui.dart';

class ExpenseManagementScreen extends StatefulWidget {
  const ExpenseManagementScreen({super.key});

  @override
  State<ExpenseManagementScreen> createState() =>
      _ExpenseManagementScreenState();
}

class _ExpenseManagementScreenState extends State<ExpenseManagementScreen> {
  static const _ink = Color(0xFF172C3D);
  static const _paper = Color(0xFFF6F4EF);
  static const _muted = Color(0xFF79858B);
  static const _green = Color(0xFF34745A);

  final descriptionController = TextEditingController();
  final amountController = TextEditingController();

  final List<Map<String, dynamic>> expenses = [];

  double get totalExpenses => expenses.fold<double>(
    0,
        (sum, expense) => sum + (expense['amount'] as double),
  );

  void addExpense() {
    final description = descriptionController.text.trim();
    final amount = double.tryParse(amountController.text);

    if (description.isEmpty || amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a description and a valid amount.'),
        ),
      );
      return;
    }

    setState(() {
      expenses.insert(0, {
        'description': description,
        'amount': amount,
        'date': DateTime.now(),
      });
    });

    descriptionController.clear();
    amountController.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    descriptionController.dispose();
    amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        title: const Text('Expense Management'),
        backgroundColor: _paper,
        foregroundColor: _ink,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          const Text(
            'School expenses',
            style: TextStyle(
              color: _ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Record spending and review the transaction list.',
            style: TextStyle(color: _muted),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL RECORDED',
                  style: TextStyle(
                    color: Color(0xFFD9BE8C),
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'Rs. ${totalExpenses.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${expenses.length} transactions',
                  style: const TextStyle(
                    color: Color(0xFFD4DCE0),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: descriptionController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Expense description',
              hintText: 'For example, classroom supplies',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 11),
          TextField(
            controller: amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Amount',
              prefixText: 'Rs. ',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _ink,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: addExpense,
            icon: const Icon(Icons.add),
            label: const Text('Add expense'),
          ),
          const SizedBox(height: 23),
          const Text(
            'Transaction history',
            style: TextStyle(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (expenses.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE6E2D9)),
              ),
              child: const Text(
                'No expenses recorded yet. Add the first entry above.',
                style: TextStyle(color: _muted),
              ),
            ),
          ...expenses.map((expense) {
            final date = expense['date'] as DateTime;
            final amount = expense['amount'] as double;

            return Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: const BorderSide(color: Color(0xFFE6E2D9)),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.receipt_long_outlined,
                  color: _green,
                ),
                title: Text(
                  expense['description'] as String,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${date.day}/${date.month}/${date.year}',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
                trailing: Text(
                  'Rs. ${amount.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          const Text(
            'Entries are kept in memory for this app session.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}