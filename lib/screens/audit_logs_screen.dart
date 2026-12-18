import 'operations_widgets.dart';

class AuditLogsScreen extends OperationsListPage {
  const AuditLogsScreen({super.key})
      : super(
    title: 'Audit logs',
    storeKey: 'auditLogs',
    description: 'Review recorded administrative activity.',
    fields: const ['Search activity', 'Actor', 'Time'],
  );
}