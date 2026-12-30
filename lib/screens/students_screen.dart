import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'school_shell.dart';
import 'school_theme.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final _search = TextEditingController();
  String _grade = 'All classes';
  final List<List<String>> _students = const [
    ['ST-24018', 'Ayesha Khan', 'Grade 6 · Section A', 'Active'],
    ['ST-24021', 'Muhammad Hamza', 'Grade 6 · Section A', 'Active'],
    ['ST-23877', 'Maryam Siddiqui', 'Grade 8 · Section B', 'Active'],
    ['ST-23710', 'Ibrahim Ahmed', 'Grade 5 · Section C', 'Active'],
    ['ST-23692', 'Fatima Noor', 'Grade 7 · Section A', 'On leave'],
    ['ST-23541', 'Zain Ali', 'Grade 6 · Section B', 'Active'],
  ];
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _students
        .where(
          (s) =>
              (_grade == 'All classes' || s[2].startsWith(_grade)) &&
              s
                  .join(' ')
                  .toLowerCase()
                  .contains(_search.text.trim().toLowerCase()),
        )
        .toList();
    final active = _students.where((s) => s[3] == 'Active').length;
    return SchoolPage(
      title: 'Students',
      action: IconButton(
        tooltip: 'Add student',
        icon: const Icon(Icons.person_add_alt_1_rounded),
        onPressed: () => context.push('/students/add'),
      ),
      child: PageContent(
        title: 'Student directory',
        subtitle: 'Search and manage school enrolment · Demo records',
        children: [
          const SchoolBanner(
            title: 'Our Students',
            subtitle: 'One place for enrolment, class details and profiles',
            icon: Icons.school_outlined,
          ),
          const SizedBox(height: 14),
          SchoolStatsGrid(
            children: [
              SchoolStatCard(
                title: 'Total students',
                value: '${_students.length}',
                note: 'Demo student directory',
                icon: Icons.groups_rounded,
              ),
              SchoolStatCard(
                title: 'Active',
                value: '$active',
                note: 'Currently active',
                icon: Icons.verified_outlined,
                color: SchoolColors.green,
              ),
              SchoolStatCard(
                title: 'On leave',
                value: '${_students.length - active}',
                note: 'Temporarily away',
                icon: Icons.event_busy_outlined,
                color: SchoolColors.gold,
              ),
              const SchoolStatCard(
                title: 'Sections',
                value: '5',
                note: 'Demo classes',
                icon: Icons.class_outlined,
                color: SchoolColors.blue,
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) {
              final filter = DropdownButtonFormField<String>(
                itemHeight: null,
                menuMaxHeight: 360,
                borderRadius: const BorderRadius.all(Radius.circular(14)),
                isDense: false,
                initialValue: _grade,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Class filter',
                  prefixIcon: Icon(Icons.filter_list),
                ),
                items:
                    ['All classes', 'Grade 5', 'Grade 6', 'Grade 7', 'Grade 8']
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                onChanged: (v) => setState(() => _grade = v ?? 'All classes'),
              );
              final search = TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search name or admission no.',
                ),
              );
              return box.maxWidth < 650
                  ? Column(
                      children: [search, const SizedBox(height: 10), filter],
                    )
                  : Row(
                      children: [
                        Expanded(flex: 2, child: search),
                        const SizedBox(width: 12),
                        Expanded(child: filter),
                      ],
                    );
            },
          ),
          const SizedBox(height: 20),
          SectionHeading(
            '${filtered.length} students',
            trailing: TextButton.icon(
              onPressed: () => context.push('/students/add'),
              icon: const Icon(Icons.add),
              label: const Text('Add student'),
            ),
          ),
          if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(36),
                child: Center(child: Text('No students match your search.')),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < filtered.length; i++) ...[
                    _StudentRow(student: filtered[i]),
                    if (i != filtered.length - 1)
                      const Divider(indent: 16, endIndent: 16),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Demo directory: connect real enrolment records to display live students.',
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.student});
  final List<String> student;
  @override
  Widget build(BuildContext context) {
    final initials = student[1].split(' ').map((w) => w[0]).take(2).join();
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
      onTap: () => context.push('/student/${student[0]}'),
      leading: CircleAvatar(
        backgroundColor: SchoolColors.gold.withValues(alpha: .22),
        foregroundColor: SchoolColors.ink,
        child: Text(
          initials,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      title: Text(
        student[1],
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${student[0]} · ${student[2]}',
        style: const TextStyle(fontSize: 11),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (MediaQuery.sizeOf(context).width >= 490)
            StatusTag(
              student[3],
              color: student[3] == 'Active'
                  ? SchoolColors.green
                  : SchoolColors.amber,
            ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            color: Theme.of(context).colorScheme.primary,
          ),
        ],
      ),
    );
  }
}
