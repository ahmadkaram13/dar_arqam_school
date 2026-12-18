import 'operations_widgets.dart';

class AddEditFeeStructureScreen extends OperationsFormPage {
  const AddEditFeeStructureScreen({super.key})
      : super(
    title: 'Fee structure',
    storeKey: 'feeStructures',
    fields: const [
      'Structure name',
      'Class or grade',
      'Amount (PKR)',
      'Billing period',
    ],
    statuses: const ['Active', 'Pending'],
  );
}