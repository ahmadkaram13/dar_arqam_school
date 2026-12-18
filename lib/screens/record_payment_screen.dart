import 'operations_widgets.dart';

class RecordPaymentScreen extends OperationsFormPage {
  const RecordPaymentScreen({super.key})
      : super(
    title: 'Record payment',
    storeKey: 'payments',
    fields: const [
      'Student or voucher',
      'Amount (PKR)',
      'Payment method',
      'Receipt reference',
    ],
    statuses: const ['Paid', 'Pending'],
  );
}