import 'operations_widgets.dart';

class AddExpenseScreen extends OperationsFormPage {
  const AddExpenseScreen({super.key})
      : super(
    title: 'Add expense',
    storeKey: 'expenses',
    fields: const [
      'Description',
      'Category',
      'Amount (PKR)',
      'Reference',
    ],
  );
}