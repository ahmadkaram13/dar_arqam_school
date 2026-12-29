import 'package:material_ui/material_ui.dart';

import 'school_shell.dart';
import 'school_theme.dart';

class StudentDetailScreen extends StatelessWidget {
  const StudentDetailScreen({required this.studentId, super.key});
  final String studentId;
  @override
  Widget build(BuildContext context) {
    final demo = studentId == 'ST-24018';
    final name = demo ? 'Ayesha Khan' : 'Student profile';
    return SchoolPage(
      title: 'Student profile',
      child: PageContent(
        title: name,
        subtitle: 'Admission no. $studentId',
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 28,
                    backgroundColor: Color(0xFFE9E5DA),
                    foregroundColor: SchoolColors.ink,
                    child: Text(
                      'AK',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Grade 6 · Section A',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Academic year 2026–27',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const StatusTag('Active'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeading('Student information'),
          const _DetailLine(label: 'Guardian', value: 'Imran Khan'),
          const _DetailLine(label: 'Contact', value: '+92 300 000 0000'),
          const _DetailLine(label: 'Date of birth', value: '14 March 2014'),
          const _DetailLine(label: 'Enrollment', value: 'April 2020'),
          const SizedBox(height: 20),
          const SectionHeading('At a glance'),
          const Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Attendance',
                  value: '96%',
                  note: 'This term',
                  accent: SchoolColors.green,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: MetricTile(
                  label: 'Fee balance',
                  value: 'PKR 0',
                  note: 'No dues',
                  accent: SchoolColors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Profile information is sample data for interface preview.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ],
    ),
  );
}
