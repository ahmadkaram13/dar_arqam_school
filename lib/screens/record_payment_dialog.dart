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
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        icon: const Icon(Icons.payments_outlined),
        title: const Text('Record payment'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: studentController,
                decoration: const InputDecoration(
                  labelText: 'Student or voucher *',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount (PKR) *',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: (value) => (int.tryParse(value ?? '') ?? 0) <= 0
                    ? 'Enter a valid amount'
                    : null,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: methodController,
                decoration: const InputDecoration(
                  labelText: 'Payment method *',
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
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
      ref
          .read(operationsStoreProvider.notifier)
          .add(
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
