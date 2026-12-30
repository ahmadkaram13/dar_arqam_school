import 'package:material_ui/material_ui.dart';

class FeeManagementScreen extends StatefulWidget {
  const FeeManagementScreen({super.key});

  @override
  State<FeeManagementScreen> createState() => _FeeManagementScreenState();
}

class _FeeManagementScreenState extends State<FeeManagementScreen> {
  static const _green = Color(0xFF34745A);
  static const _red = Color(0xFFB54E47);

  final searchController = TextEditingController();
  String selectedMonth = 'October';
  String filter = 'All';

  final List<Map<String, dynamic>> students = [
    {'name': 'Ali Ahmed', 'class': 'Class 5', 'total': 5000.0, 'paid': 5000.0},
    {
      'name': 'Hassan Raza',
      'class': 'Class 4',
      'total': 5000.0,
      'paid': 3000.0,
    },
    {'name': 'Ayesha Noor', 'class': 'Class 3', 'total': 4500.0, 'paid': 0.0},
    {
      'name': 'Fatima Khan',
      'class': 'Class 2',
      'total': 4000.0,
      'paid': 2000.0,
    },
    {
      'name': 'Usman Tariq',
      'class': 'Class 6',
      'total': 5500.0,
      'paid': 1500.0,
    },
  ];

  double get total =>
      students.fold(0.0, (sum, student) => sum + student['total']);

  double get collected =>
      students.fold(0.0, (sum, student) => sum + student['paid']);

  double get remaining => total - collected;

  List<Map<String, dynamic>> get filteredStudents {
    final query = searchController.text.trim().toLowerCase();

    return students.where((student) {
      final nameMatches = (student['name'] as String).toLowerCase().contains(
        query,
      );
      final classMatches = (student['class'] as String).toLowerCase().contains(
        query,
      );
      final balance =
          (student['total'] as double) - (student['paid'] as double);

      final filterMatches =
          filter == 'All' ||
          (filter == 'Paid' && balance == 0) ||
          (filter == 'Due' && balance > 0);

      return (nameMatches || classMatches) && filterMatches;
    }).toList();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> recordPayment(Map<String, dynamic> student) async {
    final controller = TextEditingController();
    final balance = (student['total'] as double) - (student['paid'] as double);

    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: const Text('Record payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              student['name'] as String,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text('Outstanding: Rs. ${balance.toStringAsFixed(0)}'),
            const SizedBox(height: 18),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount received',
                prefixText: 'Rs. ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              if (value != null && value > 0 && value <= balance) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Record'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (!mounted || amount == null) return;

    setState(() {
      student['paid'] = (student['paid'] as double) + amount;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment of Rs. ${amount.toStringAsFixed(0)} recorded.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Fee Management'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Text(
            'Fee collection',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Review balances and record payments.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _summary('Collected', collected, _green)),
              const SizedBox(width: 9),
              Expanded(child: _summary('Outstanding', remaining, _red)),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  itemHeight: null,
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  isDense: false,
                  isExpanded: true,
                  initialValue: selectedMonth,
                  decoration: InputDecoration(
                    labelText: 'Month',
                    filled: true,
                    fillColor: Theme.of(context).colorScheme.surface,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'October', child: Text('October')),
                    DropdownMenuItem(
                      value: 'November',
                      child: Text('November'),
                    ),
                    DropdownMenuItem(
                      value: 'December',
                      child: Text('December'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => selectedMonth = value);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          TextField(
            controller: searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search student or class',
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 11),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final value in const ['All', 'Due', 'Paid'])
                ChoiceChip(
                  label: Text(value),
                  selected: filter == value,
                  onSelected: (_) => setState(() => filter = value),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '${filteredStudents.length} students · $selectedMonth',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 9),
          if (filteredStudents.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No students match this search.',
                textAlign: TextAlign.center,
              ),
            ),
          ...filteredStudents.map((student) {
            final fee = student['total'] as double;
            final paid = student['paid'] as double;
            final balance = fee - paid;
            final isPaid = balance <= 0;

            return Card(
              color: Theme.of(context).colorScheme.surface,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                student['name'] as String,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                student['class'] as String,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _status(isPaid ? 'Paid' : 'Due', isPaid),
                      ],
                    ),
                    const Divider(height: 22),
                    Row(
                      children: [
                        Expanded(child: _amount('Fee', fee)),
                        Expanded(child: _amount('Paid', paid)),
                        Expanded(child: _amount('Balance', balance)),
                      ],
                    ),
                    if (!isPaid) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => recordPayment(student),
                          icon: const Icon(Icons.add_card_outlined, size: 18),
                          label: const Text('Record payment'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 5),
          Text(
            'Sample records only. Payments are saved in this screen preview.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(String label, double value, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 23, height: 3, color: color),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Rs. ${value.toStringAsFixed(0)}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _amount(String label, double value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Rs. ${value.toStringAsFixed(0)}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _status(String label, bool paid) {
    final color = paid ? _green : _red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}
