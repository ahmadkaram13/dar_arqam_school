import 'operations_widgets.dart';

class StaffDetailScreen extends OperationsFormPage {
  const StaffDetailScreen({super.key})
      : super(
    title: 'Staff details',
    storeKey: 'staff',
    fields: const [
      'Staff name',
      'Role',
      'Contact',
      'Staff identifier',
    ],
    statuses: const ['Active', 'Pending'],
  );
}