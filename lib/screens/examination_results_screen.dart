import 'operations_widgets.dart';

class ExaminationResultsScreen extends OperationsListPage {
  const ExaminationResultsScreen({super.key})
      : super(
    title: 'Examination results',
    storeKey: 'results',
    description: 'Record and review examination outcomes.',
    createLabel: 'Add result',
    fields: const [
      'Student name',
      'Examination',
      'Subject',
      'Marks',
    ],
    statuses: const ['Pending', 'Approved'],
  );
}