import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';

import 'school_shell.dart';
import 'school_theme.dart';
import 'school_records.dart';

enum AttendanceStatus { unmarked, present, absent, late, onLeave }

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});
  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  static const _blue = Color(0xFF185ABD);
  static const _yellow = Color(0xFFFFCA28);
  static const _softBlue = Color(0xFFEDF4FF);

  final _searchController = TextEditingController();
  List<SchoolStudent> _students = [];
  Map<String, String> _stored = {};
  final Map<String, AttendanceStatus> _draft = {};
  String _selectedClass = 'All classes';
  List<String> _classes = ['All classes'];
  DateTime _selectedDate = DateTime.now();
  bool _busy = false;

  AttendanceStatus _parse(String? value) => switch (value) {
    'present' => AttendanceStatus.present,
    'absent' => AttendanceStatus.absent,
    'late' => AttendanceStatus.late,
    'leave' => AttendanceStatus.onLeave,
    _ => AttendanceStatus.unmarked,
  };

  String _encode(AttendanceStatus value) => switch (value) {
    AttendanceStatus.present => 'present',
    AttendanceStatus.absent => 'absent',
    AttendanceStatus.late => 'late',
    AttendanceStatus.onLeave => 'leave',
    AttendanceStatus.unmarked => 'unmarked',
  };

  List<AttendanceStatus> get _statuses => [
    for (final student in _students)
      _draft[student.id] ?? _parse(_stored[student.id]),
  ];

  int _count(AttendanceStatus status) =>
      _statuses.where((s) => s == status).length;
  int get _marked => _students.length - _count(AttendanceStatus.unmarked);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _markStudent(int index, AttendanceStatus status) {
    setState(() => _draft[_students[index].id] = status);
  }

  void _markAllPresent() {
    setState(() {
      for (final student in _students) {
        _draft[student.id] = AttendanceStatus.present;
      }
    });
  }

  Future<void> _chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: 'Select attendance date',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _draft.clear();
      });
    }
  }

  Future<void> _savePreview() async {
    if (_marked != _students.length || _students.isEmpty || _busy) return;
    final values = {
      for (var i = 0; i < _students.length; i++)
        _students[i].id: _encode(_statuses[i]),
    };
    setState(() => _busy = true);
    try {
      await SchoolRecords.saveAttendance(_selectedDate, values);
      if (!mounted) return;
      setState(_draft.clear);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Attendance saved locally.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save attendance: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolAuthGate(
      child: StreamBuilder<List<SchoolStudent>>(
        stream: SchoolRecords.students(),
        builder: (context, studentSnapshot) {
          if (studentSnapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Text(
                  'Could not load students: ${studentSnapshot.error}',
                ),
              ),
            );
          }
          if (!studentSnapshot.hasData) {
            return const Scaffold(body: Center(child: SchoolProgress()));
          }
          final all = studentSnapshot.data!;
          final classList = all.map((s) => s.grade).toSet().toList()..sort();
          _classes = ['All classes', ...classList];
          final activeClass = _classes.contains(_selectedClass)
              ? _selectedClass
              : 'All classes';
          _students = all
              .where(
                (student) =>
                    activeClass == 'All classes' ||
                    student.grade == activeClass,
              )
              .toList();
          return StreamBuilder<Map<String, String>>(
            stream: SchoolRecords.attendance(_selectedDate),
            builder: (context, attendanceSnapshot) {
              if (attendanceSnapshot.hasError) {
                return Scaffold(
                  body: Center(
                    child: Text(
                      'Could not load attendance: ${attendanceSnapshot.error}',
                    ),
                  ),
                );
              }
              if (!attendanceSnapshot.hasData) {
                return const Scaffold(body: Center(child: SchoolProgress()));
              }
              _stored = attendanceSnapshot.data!;
              final shown = <int>[
                for (var i = 0; i < _students.length; i++)
                  if (_students[i].name.toLowerCase().contains(
                    _searchController.text.trim().toLowerCase(),
                  ))
                    i,
              ];
              final completed =
                  _students.isNotEmpty && _marked == _students.length;
              final dateText = MaterialLocalizations.of(context)
                  .formatMediumDate(_selectedDate);
              final saved =
                  !_busy &&
                  _students.isNotEmpty &&
                  _draft.isEmpty &&
                  _students.every((student) => _stored.containsKey(student.id));
              return SchoolPage(
                title: 'Attendance',
                action: IconButton(
                  tooltip: 'Select attendance date',
                  onPressed: _chooseDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
                child: PageContent(
                  title: 'Attendance register',
                  subtitle: 'Mark and review daily class attendance',
                  children: [
                    _header(dateText),
                    const SizedBox(height: 18),
                    _filters(dateText),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 650;
                        final width = wide
                            ? (constraints.maxWidth - 30) / 4
                            : (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _stat(
                              'Students',
                              '${_students.length}',
                              Icons.groups_2_outlined,
                              _blue,
                              width,
                            ),
                            _stat(
                              'Present',
                              '${_count(AttendanceStatus.present)}',
                              Icons.check_circle_outline,
                              const Color(0xFF20805A),
                              width,
                            ),
                            _stat(
                              'Absent',
                              '${_count(AttendanceStatus.absent)}',
                              Icons.cancel_outlined,
                              const Color(0xFFB94242),
                              width,
                            ),
                            _stat(
                              'Late / Leave',
                              '${_count(AttendanceStatus.late) + _count(AttendanceStatus.onLeave)}',
                              Icons.schedule_outlined,
                              const Color(0xFF9A6B0D),
                              width,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Marking progress',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$_marked / ${_students.length}',
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: _students.isEmpty
                                    ? 0
                                    : _marked / _students.length,
                                minHeight: 9,
                                backgroundColor: _softBlue,
                                color: _yellow,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              saved
                                  ? 'Saved locally'
                                  : completed
                                  ? 'All students marked. Ready to save.'
                                  : '${_students.length - _marked} students still unmarked',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SectionHeading(
                      'Student roll',
                      trailing: TextButton.icon(
                        onPressed: _students.isEmpty ? null : _markAllPresent,
                        icon: const Icon(Icons.done_all, size: 17),
                        label: const Text('Mark all present'),
                      ),
                    ),
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search students by name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: shown.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(28),
                              child: Center(
                                child: Text(
                                  'No registered students match your search.',
                                ),
                              ),
                            )
                          : Column(
                              children: [
                                for (var i = 0; i < shown.length; i++) ...[
                                  _AttendanceStudentRow(
                                    index: shown[i],
                                    name: _students[shown[i]].name,
                                    status: _statuses[shown[i]],
                                    onChanged: (status) =>
                                        _markStudent(shown[i], status),
                                  ),
                                  if (i < shown.length - 1)
                                    const Divider(indent: 16, endIndent: 16),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        onPressed: completed && !_busy ? _savePreview : null,
                        icon: Icon(
                          saved ? Icons.verified_outlined : Icons.save_outlined,
                        ),
                        label: Text(
                          _busy
                              ? 'Saving...'
                              : saved
                              ? 'Saved locally'
                              : completed
                              ? 'Save attendance'
                              : 'Mark all students to save ($_marked/${_students.length})',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Attendance records are stored locally on this device.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _header(String dateText) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: SchoolColors.ink,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.fact_check_outlined,
              color: _yellow,
              size: 28,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Daily attendance',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateText,
                  style: const TextStyle(
                    color: Color(0xFFDCE8F8),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters(String dateText) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 560;
        final classField = DropdownButtonFormField<String>(
          key: ValueKey(_selectedClass),
          initialValue: _selectedClass,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Class and section',
            prefixIcon: Icon(Icons.school_outlined),
          ),
          items: _classes
              .map((name) => DropdownMenuItem(value: name, child: Text(name)))
              .toList(),
          onChanged: (value) {
            if (value != null) setState(() => _selectedClass = value);
          },
        );
        final dateField = OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            foregroundColor: _blue,
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          onPressed: _chooseDate,
          icon: const Icon(Icons.calendar_today_outlined, size: 17),
          label: Text(dateText),
        );
        if (wide) {
          return Row(
            children: [
              Expanded(flex: 3, child: classField),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: dateField),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [classField, const SizedBox(height: 10), dateField],
        );
      },
    );
  }

  Widget _stat(
    String label,
    String value,
    IconData icon,
    Color accent,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: accent, size: 23),
              const SizedBox(height: 9),
              Text(
                value,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendanceStudentRow extends StatelessWidget {
  const _AttendanceStudentRow({
    required this.index,
    required this.name,
    required this.status,
    required this.onChanged,
  });

  final int index;
  final String name;
  final AttendanceStatus status;
  final ValueChanged<AttendanceStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF185ABD);
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first)
        .join();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 640;
          final identity = Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFEDF4FF),
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: blue,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,

                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      'Roll ${index + 1}  ·  ${_label(status)}',
                      style: TextStyle(
                        color: status == AttendanceStatus.unmarked
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : _color(context, status),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final buttons = Wrap(
            alignment: WrapAlignment.start,
            spacing: 5,
            runSpacing: 6,
            children: [
              for (final item in AttendanceStatus.values.skip(1))
                _StatusChip(
                  status: item,
                  selected: status == item,
                  onTap: () => onChanged(item),
                ),
            ],
          );
          if (wide) {
            return Row(
              children: [
                Expanded(flex: 2, child: identity),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: buttons),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [identity, const SizedBox(height: 12), buttons],
          );
        },
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final AttendanceStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _color(context, status);
    return ChoiceChip(
      label: Text(_label(status)),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: color.withValues(alpha: 0.14),
      backgroundColor: Theme.of(context).colorScheme.surface,
      side: BorderSide(
        color: selected ? color : Theme.of(context).colorScheme.outlineVariant,
      ),
      labelStyle: TextStyle(
        color: selected
            ? color
            : Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

String _label(AttendanceStatus status) => switch (status) {
  AttendanceStatus.unmarked => 'Not marked',
  AttendanceStatus.present => 'Present',
  AttendanceStatus.absent => 'Absent',
  AttendanceStatus.late => 'Late',
  AttendanceStatus.onLeave => 'On leave',
};

Color _color(BuildContext context, AttendanceStatus status) => switch (status) {
  AttendanceStatus.present => schoolInk(context, SchoolColors.green),
  AttendanceStatus.absent => schoolInk(context, SchoolColors.red),
  AttendanceStatus.late => schoolInk(context, SchoolColors.amber),
  AttendanceStatus.onLeave => schoolInk(context, SchoolColors.blue),
  AttendanceStatus.unmarked => Theme.of(context).colorScheme.onSurfaceVariant,
};
