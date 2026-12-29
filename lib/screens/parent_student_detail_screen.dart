import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'school_theme.dart';

class ParentStudentDetailScreen extends StatefulWidget {
  const ParentStudentDetailScreen({super.key});

  @override
  State<ParentStudentDetailScreen> createState() =>
      _ParentStudentDetailScreenState();
}

class _ParentStudentDetailScreenState extends State<ParentStudentDetailScreen> {
  int _selectedChild = 0;
  final _children = ['Ayesha Khan', 'Hamza Khan'];
  final _attendanceDays = List.generate(30, (index) => index + 1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/parent');
            }
          },
        ),
        title: const Text('Student details'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Family portal',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: List.generate(
              _children.length,
              (index) => ChoiceChip(
                label: Text(_children[index]),
                selected: _selectedChild == index,
                onSelected: (_) => setState(() => _selectedChild = index),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _children[_selectedChild],
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Grade 6 · Section A · Admission ST-24018',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Expanded(
                        child: MetricTile(
                          label: 'Average',
                          value: '87%',
                          note: 'Current term',
                          accent: SchoolColors.green,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: MetricTile(
                          label: 'Class rank',
                          value: '4 / 28',
                          note: 'Current term',
                          accent: SchoolColors.gold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const MetricTile(
                    label: 'Attendance',
                    value: '96%',
                    note: 'This month',
                    accent: SchoolColors.blue,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeading('October attendance'),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _attendanceDays.map((day) {
              final color = day % 11 == 0
                  ? SchoolColors.red
                  : day % 7 == 0
                  ? SchoolColors.amber
                  : SchoolColors.green;

              return Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
          ),
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Green: present · Yellow: leave · Red: absent',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeading('Latest exam results'),
          for (final result in const [
            ('English', 88),
            ('Mathematics', 82),
            ('Science', 91),
          ])
            Card(
              child: ListTile(
                title: Text(result.$1),
                trailing: Text('${result.$2}%'),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(
                    value: result.$2 / 100,
                    color: SchoolColors.green,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .outlineVariant,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 18),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline, color: SchoolColors.amber),
              title: Text('Outstanding fee'),
              subtitle: Text('PKR 6,000 · Due 10 Nov 2026'),
              trailing: StatusTag('DUE'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Online payment needs a payment gateway.'),
                ),
              );
            },
            icon: const Icon(Icons.payment_outlined),
            label: const Text('Pay online'),
          ),
          TextButton.icon(
            onPressed: () => context.push('/fees/voucher'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('View / download voucher'),
          ),
        ],
      ),
    );
  }
}
