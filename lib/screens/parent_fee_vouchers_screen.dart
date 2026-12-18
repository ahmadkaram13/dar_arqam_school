import 'operations_widgets.dart';

class ParentFeeVouchersScreen extends OperationsListPage {
  const ParentFeeVouchersScreen({super.key})
      : super(
    title: 'Fee vouchers',
    storeKey: 'parentVouchers',
    description: 'View fee vouchers shared with your family.',
    fields: const [
      'Voucher number',
      'Billing period',
      'Amount (PKR)',
    ],
    statuses: const ['Pending', 'Paid', 'Overdue'],
  );
}