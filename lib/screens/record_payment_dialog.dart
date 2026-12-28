import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'operations_data.dart';

Future<void> showRecordPaymentDialog(
    BuildContext context,
    WidgetRef ref,
    ) async {
  final formKey = GlobalKey<FormState>();
  final studentController = TextEditingController();
  final amountController = TextEditingController();
  final methodController = TextEditingController();

  try {
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Record payment'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: studentController,
                decoration: const InputDecoration(
                  labelText: 'Student or voucher',
                ),
                validator: (value) =>
                value == null || value.trim().isEmpty
                    ? 'Required'
                    : null,
              ),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount (PKR)',
                ),
                validator: (value) =>
                (int.tryParse(value ?? '') ?? 0) <= 0
                    ? 'Enter a valid amount'
                    : null,
              ),
              TextFormField(
                controller: methodController,
                decoration: const InputDecoration(
                  labelText: 'Payment method',
                ),
                validator: (value) =>
                value == null || value.trim().isEmpty
                    ? 'Required'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      ref.read(operationsStoreProvider.notifier).add(
        'payments',
        SchoolRecord(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: studentController.text.trim(),
          subtitle: 'Payment · ${methodController.text.trim()}',
          amount: int.parse(amountController.text),
          status: 'Paid',
        ),
      );
    }
  } finally {
    studentController.dispose();
    amountController.dispose();
    methodController.dispose();
  }
}