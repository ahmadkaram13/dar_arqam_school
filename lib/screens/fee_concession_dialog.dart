import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'fee_concession.dart';
import 'school_finance.dart';

typedef ConcessionRequest = ({
  int amount,
  String basis,
  String type,
  String sibling,
});

class FeeConcessionDialog extends StatefulWidget {
  const FeeConcessionDialog({
    super.key,
    required this.invoice,
    required this.name,
    required this.previous,
  });

  final SchoolInvoice invoice;
  final String name;
  final int previous;

  @override
  State<FeeConcessionDialog> createState() => _FeeConcessionDialogState();
}

class _FeeConcessionDialogState extends State<FeeConcessionDialog> {
  static const types = [
    'Sibling concession',
    'Merit scholarship',
    'Financial assistance',
    'General discount',
  ];
  String type = types.first;
  bool percentage = false;
  String input = '';
  String admission = '';

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;
    final sibling = type == types.first;
    final ownNumber =
        admission.toLowerCase() == invoice.studentId.trim().toLowerCase();
    final value = int.tryParse(input) ?? 0;
    final amount = concessionAmount(
      billed: invoice.amountDue,
      paid: invoice.paid,
      value: value,
      percentage: percentage,
    );
    final money = SchoolFinance.pkr;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      actionsOverflowButtonSpacing: 8,
      scrollable: true,
      icon: const Icon(Icons.discount_outlined),
      title: const Text('Invoice discount'),
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${widget.name} • ${invoice.studentId} • ${invoice.month}'),
            Text(
              'Billed ${money(invoice.amountDue)} • Paid ${money(invoice.paid)}',
            ),
            if (widget.previous > 0)
              Text(
                'Already discounted by ${money(widget.previous)}. '
                'This will add another discount.',
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              itemHeight: null,
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              isDense: false,
              initialValue: type,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.sell_outlined),
                labelText: 'Reason',
              ),
              items: [
                for (final option in types)
                  DropdownMenuItem(value: option, child: Text(option)),
              ],
              onChanged: (v) => setState(() {
                if (v != type) admission = '';
                type = v ?? type;
              }),
            ),
            if (sibling) const SizedBox(height: 18),
            if (sibling)
              TextField(
                decoration: InputDecoration(
                  labelText: 'Sibling admission number',
                  errorText: ownNumber ? 'Choose a different student' : null,
                ),
                onChanged: (v) => setState(() => admission = v.trim()),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Percentage of billed total'),
              value: percentage,
              onChanged: (v) => setState(() {
                percentage = v;
                input = '';
              }),
            ),
            TextField(
              key: ValueKey(percentage),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(percentage ? 3 : 9),
              ],
              decoration: InputDecoration(
                prefixIcon: Icon(
                  percentage ? Icons.percent : Icons.payments_outlined,
                ),
                labelText: percentage ? 'Percentage (1–100)' : 'Amount (PKR)',
                errorMaxLines: 3,
                errorText: input.isEmpty || amount != null ? null : 'Use a valid discount of at least Rs. 1 within the unpaid balance.',
              ),
              onChanged: (v) => setState(() => input = v),
            ),
            const SizedBox(height: 12),
            const Divider(height: 24),
            Text('Outstanding now   ${money(invoice.balance)}'),
            if (amount != null) ...[
              Text('Discount   ${money(amount)}'),
              Text(
                'Remaining   ${money(invoice.balance - amount)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
            const Text(
              'This invoice only. Future monthly rates stay unchanged.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed:
              amount == null || (sibling && (admission.isEmpty || ownNumber))
              ? null
              : () {
                  Navigator.pop<ConcessionRequest>(context, (
                    amount: amount,
                    basis: percentage
                        ? '$value% of billed total'
                        : 'PKR $value',
                    type: type,
                    sibling: sibling ? admission : '',
                  ));
                },
          child: const Text('Review'),
        ),
      ],
    );
  }
}
