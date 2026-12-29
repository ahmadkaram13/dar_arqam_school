import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'operations_data.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class ParentDashboardScreen extends ConsumerWidget {
  const ParentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updates =
        ref.watch(operationsStoreProvider)['parentAttendance'] ??
        const <SchoolRecord>[];

    return SchoolPage(
      title: 'Parent portal',
      child: PageContent(
        title: 'Family overview',
        subtitle: 'Information shared by your school',
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'STUDENT',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Student profile unavailable',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your linked student profile will appear here after sign in.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          SectionHeading('Recent updates · ${updates.length}'),
          if (updates.isEmpty)
            Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No school updates are available yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          for (final update in updates)
            Card(
              child: ListTile(
                title: Text(update.title),
                subtitle: Text(update.subtitle),
                trailing: update.status.isEmpty
                    ? null
                    : StatusTag(update.status),
              ),
            ),
        ],
      ),
    );
  }
}
