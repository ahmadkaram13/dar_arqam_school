import 'package:material_ui/material_ui.dart';

class StudentListScreen extends StatefulWidget {
  const StudentListScreen({super.key});

  @override
  State<StudentListScreen> createState() => _StudentListScreenState();
}

class _StudentListScreenState extends State<StudentListScreen> {
  static const Color _ink = Color(0xFF102B50);
  static const Color _gold = Color(0xFF185ABD);

  final TextEditingController _searchController = TextEditingController();
  String _selectedClass = 'All classes';

  final List<Map<String, String>> _students = const [
    {'name': 'Ali Ahmed', 'class': 'Class 5', 'roll': '101'},
    {'name': 'Ayesha Khan', 'class': 'Class 4', 'roll': '102'},
    {'name': 'Hassan Ali', 'class': 'Class 6', 'roll': '103'},
    {'name': 'Fatima Noor', 'class': 'Class 3', 'roll': '104'},
    {'name': 'Usman Tariq', 'class': 'Class 5', 'roll': '105'},
  ];

  List<Map<String, String>> get _filteredStudents {
    final query = _searchController.text.trim().toLowerCase();

    return _students.where((student) {
      final matchesClass =
          _selectedClass == 'All classes' || student['class'] == _selectedClass;

      final matchesSearch =
          student['name']!.toLowerCase().contains(query) ||
          student['roll']!.toLowerCase().contains(query) ||
          student['class']!.toLowerCase().contains(query);

      return matchesClass && matchesSearch;
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final students = _filteredStudents;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Student List'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: _ink,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Text(
            'Student directory',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Search students and open a profile for more details.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name, class, or roll number',
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            itemHeight: null,
            menuMaxHeight: 360,
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            isDense: false,
            isExpanded: true,
            initialValue: _selectedClass,
            decoration: InputDecoration(
              labelText: 'Filter by class',
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'All classes',
                child: Text('All classes'),
              ),
              DropdownMenuItem(value: 'Class 3', child: Text('Class 3')),
              DropdownMenuItem(value: 'Class 4', child: Text('Class 4')),
              DropdownMenuItem(value: 'Class 5', child: Text('Class 5')),
              DropdownMenuItem(value: 'Class 6', child: Text('Class 6')),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() => _selectedClass = value);
              }
            },
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Enrolled students',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${students.length} shown',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          if (students.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Text(
                'No students match your search.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ...students.map((student) {
            final name = student['name']!;
            final initials = name
                .split(' ')
                .map((part) => part[0])
                .take(2)
                .join();

            return Card(
              color: Theme.of(context).colorScheme.surface,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 5,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => StudentDetailScreen(
                        name: name,
                        studentClass: student['class']!,
                        rollNumber: student['roll']!,
                      ),
                    ),
                  );
                },
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFE9E5DA),
                  foregroundColor: _ink,
                  child: Text(
                    initials,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                title: Text(
                  name,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${student['class']}  ·  Roll no. ${student['roll']}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right, color: _gold),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class StudentDetailScreen extends StatelessWidget {
  const StudentDetailScreen({
    super.key,
    required this.name,
    required this.studentClass,
    required this.rollNumber,
  });

  static const Color _ink = Color(0xFF102B50);
  static const Color _gold = Color(0xFF185ABD);

  final String name;
  final String studentClass;
  final String rollNumber;

  @override
  Widget build(BuildContext context) {
    final initials = name.split(' ').map((part) => part[0]).take(2).join();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Dashboard',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            Navigator.pushNamedAndRemoveUntil(
              context,
              '/home',
              (route) => false,
            );
          },
        ),
        title: const Text('Student List'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: _ink,
        elevation: 0,
      ),

      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(
            color: Theme.of(context).colorScheme.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: const Color(0xFFE9E5DA),
                    foregroundColor: _ink,
                    child: Text(
                      initials,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Student profile',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Divider(),
                  _profileRow(context, 'Class', studentClass),
                  _profileRow(context, 'Roll number', rollNumber),
                  _profileRow(context, 'Status', 'Active'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: Theme.of(context).colorScheme.surface,
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: _gold),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'This profile uses sample information. Connect your school data to show full student records.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.4,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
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
}
