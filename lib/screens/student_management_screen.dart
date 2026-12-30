import 'directory_profile.dart';
import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../services/supabase_service.dart';
import '../services/school_access.dart';

import 'school_theme.dart';
import 'school_shell.dart';
import 'school_records.dart';
import 'school_finance.dart';
import 'class_management_screen.dart';

class StudentManagementScreen extends StatefulWidget {
  const StudentManagementScreen({super.key});

  @override
  State<StudentManagementScreen> createState() =>
      _StudentManagementScreenState();
}

class _StudentManagementScreenState extends State<StudentManagementScreen> {
  List<Map<String, String>> _students = [];

  final TextEditingController _search = TextEditingController();

  bool _studentBusy = false;

  String _classFilter = 'All classes';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Map<String, String>> get _visibleStudents {
    final query = _search.text.trim().toLowerCase();

    return _students.where((student) {
      final inClass =
          _classFilter == 'All classes' || student['class'] == _classFilter;

      final matches =
          query.isEmpty ||
          student.values.any((value) => value.toLowerCase().contains(query));

      return inClass && matches;
    }).toList();
  }

  // STUDENT REGISTRATION / EDIT FORM

  Future<void> _studentForm({Map<String, String>? existing}) async {
    if (_studentBusy) return;
    _studentBusy = true;
    try {
      await _editStudent(existing: existing);
    } finally {
      _studentBusy = false;
    }
  }

  Future<void> _editStudent({Map<String, String>? existing}) async {
    final formKey = GlobalKey<FormState>();
    bool manageFees = false;
    try {
      manageFees = await SchoolFinance.canManageFees();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to verify fee permissions: $error')),
      );
      return;
    }
    if (!mounted) return;
    List<Map<String, dynamic>> classes;
    try {
      classes = await SchoolClasses.load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to load classes: $error')),
        );
      }
      return;
    }
    if (!mounted) return;
    final options = classes.map(SchoolClasses.label).toSet().toList();
    final previous = existing?['class'] ?? '';
    final matches = options
        .where(
          (v) => SchoolClasses.compact(v) == SchoolClasses.compact(previous),
        )
        .toList();
    String? selected = matches.length == 1 ? matches.single : null;
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create a class in Class management first.'),
        ),
      );
      return;
    }
    final fee = TextEditingController();
    final mobile = TextEditingController();
    final emergency = TextEditingController();
    final father = TextEditingController();
    final address = TextEditingController();
    if (existing != null) {
      try {
        final school = await SchoolClasses.school();
        final row = await SupabaseService.client
            .from('students')
            .select(
              'guardian_mobile,emergency_mobile,father_name,residential_address',
            )
            .eq('school_id', school)
            .eq('admission_no', existing['admission']!)
            .single();
        mobile.text = row['guardian_mobile']?.toString() ?? '';
        emergency.text = row['emergency_mobile']?.toString() ?? '';
        father.text = row['father_name']?.toString() ?? '';
        address.text = row['residential_address']?.toString() ?? '';
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Unable to load contacts: $error')),
          );
        }
        return;
      }
      if (!mounted) return;
    }

    final name = TextEditingController(text: existing?['name'] ?? '');

    final admission = TextEditingController(text: existing?['admission'] ?? '');

    final editing = existing != null;

    final result = await _showStudentDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        title: Text(editing ? 'Edit student' : 'Register student'),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 6),

                  // STUDENT NAME VALIDATION
                  TextFormField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Student name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (value) {
                      final text = value?.trim() ?? '';

                      if (text.isEmpty || text.length > 120) {
                        return 'Enter the student name';
                      }

                      if (!RegExp(r'^[A-Za-z]+(?: +[A-Za-z]+)*$')
                          .hasMatch(text)) {
                        return 'Only English alphabets and spaces are allowed';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 14),

                  // ADMISSION NUMBER VALIDATION
                  TextFormField(
                    controller: admission,
                    enabled: !editing,
                    decoration: const InputDecoration(
                      labelText: 'Admission number',
                      helperText: 'Leave blank for automatic generation',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: (value) {
                      final id = value?.trim() ?? '';

                      if (editing || id.isEmpty) return null;
                      if (id.length > 40) {
                        return 'Enter an admission number';
                      }

                      if (!RegExp(r'^[A-Za-z0-9-]+$').hasMatch(id)) {
                        return 'Use letters, numbers or hyphens only';
                      }

                      final duplicate = _students.any(
                        (student) =>
                            !identical(student, existing) &&
                            student['admission']!.toLowerCase() ==
                                id.toLowerCase(),
                      );

                      if (duplicate) {
                        return 'Admission number already exists';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 14),

                  for (final entry in [
                    (mobile, 'Guardian mobile'),
                    (emergency, 'Emergency mobile (optional)'),
                  ]) ...[
                    TextFormField(
                      controller: entry.$1,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      decoration: InputDecoration(
                        labelText: entry.$2,
                        hintText: '03XXXXXXXXX',
                      ),
                      validator: (v) =>
                          (entry.$1 == emergency && (v ?? '').isEmpty) ||
                              RegExp(r'^03[0-9]{9}$').hasMatch(v ?? '')
                          ? null
                          : 'Enter an 11-digit mobile starting 03',
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: father,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: "Father's name",
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(
                          r'[A-Za-z\u0621-\u063A\u0641-\u064A\u0679-\u06D2 ]',
                        ),
                      ),
                    ],
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.length < 2 || value.length > 120) {
                        return 'Enter a name of 2 to 120 letters and spaces';
                      }
                      if (!RegExp(
                        r'^[A-Za-z\u0621-\u063A\u0641-\u064A\u0679-\u06D2 ]+$',
                      ).hasMatch(value)) {
                        return 'Only alphabets and spaces are allowed';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: address,
                    maxLength: 500,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Residential address',
                      prefixIcon: Icon(Icons.home_outlined),
                    ),
                    validator: (v) => (v ?? '').trim().length < 5
                        ? 'Enter residential address'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  // CLASS / GRADE

                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    initialValue: selected,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Class / section',
                      prefixIcon: Icon(Icons.class_outlined),
                    ),
                    items: options
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: (v) => selected = v,
                    validator: (v) => v == null ? 'Select a class' : null,
                  ),
                  if (manageFees && !editing) ...[
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: fee,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Individual monthly fee (PKR)',
                        prefixText: 'Rs. ',
                        helperText: 'Enter 0 for a full scholarship',
                      ),
                      validator: (value) {
                        final n = int.tryParse(value?.trim() ?? '');
                        return n == null || n < 0 || n > 100000000
                            ? 'Enter a valid whole-rupee fee'
                            : null;
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () {
              if (!formKey.currentState!.validate()) {
                return;
              }

              Navigator.pop(dialogContext, {
                'name': name.text.trim(),
                'admission': admission.text.trim(),
                'class': selected!,
                'mobile': mobile.text,
                'emergency': emergency.text,
                'father': father.text.trim(),
                'address': address.text.trim(),
                if (manageFees && !editing) 'fee': fee.text.trim(),
              });
            },
            icon: const Icon(Icons.check_rounded),
            label: Text(editing ? 'Save changes' : 'Register'),
          ),
        ],
      ),
    );

    for (final input in [
      name,
      admission,
      mobile,
      emergency,
      fee,
      father,
      address,
    ]) {
      input.dispose();
    }
    if (!mounted || result == null) {
      return;
    }

    try {
      final school = await SchoolClasses.school();
      await SchoolRecords.syncNow();
      final saved = await SupabaseService.client.rpc(
        'save_student_profile_v4',
        params: {
          'p_school_id': school,
          'p_admission': existing != null
              ? existing['admission']!
              : result['admission']!,
          'p_editing': editing,
          'p_name': result['name']!,
          'p_grade': result['class']!,
          'p_father': result['father']!,
          'p_address': result['address']!,
          'p_mobile': result['mobile']!,
          'p_emergency': result['emergency']!,
          'p_fee': manageFees && !editing ? int.parse(result['fee']!) : null,
        },
      );
      try {
        await SchoolRecords.syncNow();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Saved online ($saved); local refresh failed: $error',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Student saved: $saved')));
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to save student: $error')));
    }
  }

  // ARCHIVE STUDENT

  Future<void> _deleteStudent(Map<String, String> student) async {
    if (_studentBusy) return;
    _studentBusy = true;
    try {
      if (!await SchoolFinance.canManageFees()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Administrator access required')),
          );
        }
        return;
      }
      if (!mounted) return;
      final reason = TextEditingController();
      final key = GlobalKey<FormState>();
      final value = await _showStudentDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          actionsOverflowButtonSpacing: 8,
          scrollable: true,
          title: const Text('Archive student'),
          content: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Archive ${student['name']}? Past fees and attendance will be retained.',
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: reason,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Leaving reason',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().length < 3 ? 'Enter a reason' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (key.currentState!.validate()) {
                  Navigator.pop(ctx, reason.text.trim());
                }
              },
              child: const Text('Archive'),
            ),
          ],
        ),
      );
      reason.dispose();
      if (value == null || !mounted) return;
      await SchoolRecords.syncNow();
      await SupabaseService.client.rpc(
        'set_student_archive_v4',
        params: {
          'p_school_id': await SchoolClasses.school(),
          'p_admission': student['admission'],
          'p_archive': true,
          'p_reason': value,
        },
      );
      await _refreshAfterArchive('Student archived');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Unable to archive: $e')));
      }
    } finally {
      _studentBusy = false;
    }
  }

  Future<void> _refreshAfterArchive(String message) async {
    try {
      await SchoolRecords.syncNow();
    } catch (e) {
      message = '$message online; local refresh failed: $e';
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _showArchived() async {
    if (_studentBusy) return;
    _studentBusy = true;
    try {
      if (!await SchoolFinance.canManageFees()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Administrator access required')),
          );
        }
        return;
      }
      final school = await SchoolClasses.school();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _ArchivedStudentsScreen(school: school),
        ),
      );
      await _refreshAfterArchive('Student directory refreshed');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Unable to open archive: $e')));
      }
    } finally {
      _studentBusy = false;
    }
  }

  // MAIN STUDENT MANAGEMENT SCREEN

  @override
  Widget build(BuildContext context) {
    return SchoolAuthGate(
      child: StreamBuilder<List<SchoolStudent>>(
        stream: SchoolRecords.students(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return SchoolPage(
              title: 'Students',
              child: Center(
                child: Text('Student loading failed: ${snapshot.error}'),
              ),
            );
          }

          // Loading
          if (!snapshot.hasData) {
            return const SchoolPage(
              title: 'Students',
              child: SchoolSkeleton(label: 'Loading student directory'),
            );
          }
          _students = snapshot.data!
              .map(
                (student) => {
                  'name': student.name,
                  'admission': student.id,
                  'class': student.grade,
                },
              )
              .toList();

          final classes =
              _students.map((student) => student['class']!).toSet().toList()
                ..sort();

          final filterOptions = ['All classes', ...classes];

          if (!filterOptions.contains(_classFilter)) {
            _classFilter = 'All classes';
          }

          final visible = _visibleStudents;

          // SchoolPage provides the same
          // bottom navigation as Attendance.

          return SchoolPage(
            title: 'Students',

            leading: IconButton(
              tooltip: 'Back to dashboard',
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  SchoolAccess.landingPath(SchoolRoleScope.roleOf(context)),
                  (route) => false,
                );
              },
            ),

            action: IconButton(
              tooltip: 'Add Student',
              onPressed: () => _studentForm(),
              icon: Icon(
                Icons.person_add_alt_1_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),

            child: Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,

              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1250),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 96),
                    children: [
                      // BLUE AND YELLOW BANNER

                      const SchoolBanner(
                        title: 'Student Management',
                        subtitle:
                            'Admissions, class records & student directory',
                        icon: Icons.school_rounded,
                      ),

                      const SizedBox(height: 16),

                      // STUDENT STATISTICS
                      _EqualStudentStats(
                        children: [
                          SchoolStatCard(
                            title: 'Registered students',
                            value: '${_students.length}',
                            note: 'Saved locally',
                            icon: Icons.groups_rounded,
                          ),

                          SchoolStatCard(
                            title: 'Classes represented',
                            value: '${classes.length}',
                            note: 'Across student records',
                            color: SchoolColors.gold,
                            icon: Icons.meeting_room_outlined,
                          ),

                          SchoolStatCard(
                            title: 'Search results',
                            value: '${visible.length}',
                            note: 'Matching current filters',
                            icon: Icons.manage_search_rounded,
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),

                      OutlinedButton.icon(
                        onPressed: _showArchived,
                        icon: const Icon(Icons.archive_outlined),
                        label: const Text('Archived students'),
                      ),
                      const SizedBox(height: 12),
                      // SEARCH AND CLASS FILTER

                      LayoutBuilder(
                        builder: (context, constraints) {
                          final searchField = TextField(
                            controller: _search,
                            onChanged: (_) {
                              setState(() {});
                            },
                            decoration: const InputDecoration(
                              hintText:
                                  'Search student name, admission no. or class',
                              prefixIcon: Icon(Icons.search_rounded),
                            ),
                          );

                          final classField = DropdownButtonFormField<String>(
                            itemHeight: null,
                            menuMaxHeight: 360,
                            borderRadius: const BorderRadius.all(Radius.circular(14)),
                            isDense: false,
                            key: ValueKey(_classFilter),
                            initialValue: _classFilter,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Class filter',
                              prefixIcon: Icon(Icons.filter_list_rounded),
                            ),
                            items: filterOptions.map((value) {
                              return DropdownMenuItem(
                                value: value,
                                child: Text(
                                  value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _classFilter = value ?? 'All classes';
                              });
                            },
                          );

                          if (constraints.maxWidth < 650) {
                            return Column(
                              children: [
                                searchField,
                                const SizedBox(height: 12),
                                classField,
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(child: searchField),
                              const SizedBox(width: 12),
                              Expanded(child: classField),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 22),

                      // STUDENT DIRECTORY
                      SectionHeading(
                        'Student directory (${visible.length})',
                        trailing: IconButton(
                          tooltip: 'Add student',
                          onPressed: () => _studentForm(),
                          icon: Icon(
                            Icons.person_add_alt_1_rounded,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),

                      if (visible.isEmpty)
                        _emptyState(_students.isEmpty)
                      else
                        LayoutBuilder(
                          builder: (context, constraints) {
                            if (constraints.maxWidth >= 750 &&
                                MediaQuery.textScalerOf(context).scale(16) <= 20) {
                              return _desktopTable(visible);
                            }

                            return Column(
                              children: visible.map((student) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _studentCard(student),
                                );
                              }).toList(),
                            );
                          },
                        ),

                      const SizedBox(height: 18),

                      Text(
                        'Records are saved in the local Hive database on this device.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ADD STUDENT BUTTON
              floatingActionButton: FloatingActionButton.extended(
                backgroundColor: SchoolColors.gold,
                foregroundColor: SchoolColors.ink,
                onPressed: () => _studentForm(),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add Student'),
              ),
            ),
          );
        },
      ),
    );
  }

  // EMPTY STATE

  Widget _emptyState(bool noStudents) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 48),
        child: Column(
          children: [
            Icon(
              Icons.people_outline_rounded,
              size: 58,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              noStudents
                  ? 'No students registered yet'
                  : 'No matching students',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              noStudents
                  ? 'Tap Add Student to create the first record.'
                  : 'Try a different search or class filter.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (!noStudents)
              TextButton.icon(
                onPressed: () => setState(() {
                  _search.clear();
                  _classFilter = 'All classes';
                }),
                icon: const Icon(Icons.filter_alt_off_outlined),
                label: const Text('Clear filters'),
              ),
            if (noStudents) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => _studentForm(),
                icon: const Icon(Icons.add),
                label: const Text('Register student'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // MOBILE STUDENT CARD

  Future<void> _openProfile(Map<String, String> student) async {
    final edit = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
      builder: (_) => DirectoryProfile(
        title: 'Student profile',
        name: student['name']!,
        subtitle: student['class']!,
        section: 'Enrolment',
        fields: {
          'Admission number': student['admission']!,
          'Class and section': student['class']!,
        },
        loadContacts: () async {
          final school = await SchoolClasses.school();
          final row = await SupabaseService.client
              .from('students')
              .select('guardian_mobile,emergency_mobile,father_name,residential_address')
              .eq('school_id', school)
              .eq('admission_no', student['admission']!)
              .isFilter('deleted_at', null)
              .single();
          return {
            "Father's name": profileValue(row['father_name']),
            'Guardian mobile': profileValue(row['guardian_mobile']),
            'Emergency mobile': profileValue(row['emergency_mobile']),
            'Address': profileValue(row['residential_address']),
          };
        },
        editLabel: 'Edit student',
      ),
    ));
    if (mounted && edit == true) await _studentForm(existing: student);
  }

  Widget _studentCard(Map<String, String> student) => DirectoryEntry(
    name: student['name']!,
    subtitle: student['class']!,
    caption: 'Admission ${student['admission']}',
    onOpen: () => _openProfile(student),
    action: PopupMenuButton<String>(
      tooltip: 'Student actions',
      onSelected: (choice) {
        if (choice == 'edit') _studentForm(existing: student);
        if (choice == 'delete') _deleteStudent(student);
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Edit student')),
        PopupMenuItem(value: 'delete', child: Text('Archive student')),
      ],
    ),
  );

  // DESKTOP STUDENT TABLE

  Widget _desktopTable(List<Map<String, String>> students) {
    return Card(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(
                SchoolColors.blue.withValues(alpha: .06),
              ),
              columns: const [
                DataColumn(label: Text('STUDENT')),
                DataColumn(label: Text('ADMISSION NO.')),
                DataColumn(label: Text('CLASS / SECTION')),
                DataColumn(label: Text('ACTIONS')),
              ],
              rows: students.map((student) {
                return DataRow(
                  cells: [
                    DataCell(
                      Row(
                        children: [
                          _avatar(student['name']!),
                          const SizedBox(width: 10),
                          Text(
                            student['name']!,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    DataCell(Text(student['admission']!)),
                    DataCell(Text(student['class']!)),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'View profile',
                            onPressed: () => _openProfile(student),
                            icon: const Icon(Icons.visibility_outlined),
                          ),
                          IconButton(
                            tooltip: 'Edit',
                            onPressed: () => _studentForm(existing: student),
                            icon: Icon(
                              Icons.edit_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Archive',
                            onPressed: () => _deleteStudent(student),
                            icon: const Icon(
                              Icons.archive_outlined,
                              color: SchoolColors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // STUDENT AVATAR

  Widget _avatar(String name) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();

    return CircleAvatar(
      radius: 20,
      backgroundColor: SchoolColors.gold.withValues(alpha: .32),
      child: Text(
        initials,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ArchivedStudentsScreen extends StatefulWidget {
  const _ArchivedStudentsScreen({required this.school});
  final String school;
  @override
  State<_ArchivedStudentsScreen> createState() =>
      _ArchivedStudentsScreenState();
}

class _ArchivedStudentsScreenState extends State<_ArchivedStudentsScreen> {
  List<Map<String, dynamic>> rows = [];
  bool busy = true;
  String error = '';
  String query = '';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        busy = true;
        error = '';
      });
    }
    try {
      final all = <Map<String, dynamic>>[];
      for (var start = 0; ; start += 100) {
        final page = await SupabaseService.client
            .from('students')
            .select(
              'id,admission_no,full_name,grade,leaving_date,leaving_reason,deleted_at',
            )
            .eq('school_id', widget.school)
            .not('deleted_at', 'is', null)
            .order('id')
            .range(start, start + 99);
        all.addAll(page);
        if (page.length < 100) break;
      }
      if (mounted) setState(() => rows = all);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _restore(Map<String, dynamic> row) async {
    if (busy) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: const Text('Restore student?'),
        content: Text(
          'Restore ${row['full_name']} using the original admission number?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await SchoolRecords.syncNow();
      await SupabaseService.client.rpc(
        'set_student_archive_v4',
        params: {
          'p_school_id': widget.school,
          'p_admission': row['admission_no'],
          'p_archive': false,
          'p_reason': null,
        },
      );
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Archived students'),
      actions: [
        IconButton(
          onPressed: busy ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          onChanged: (v) => setState(() => query = v.toLowerCase().trim()),
          decoration: const InputDecoration(
            labelText: 'Search archived students',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        if (busy) const SchoolProgress.line(),
        if (error.isNotEmpty)
          Text(error, style: const TextStyle(color: SchoolColors.red)),
        if (!busy && rows.isEmpty && error.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No archived students.'),
          ),
        for (final row in rows.where(
          (r) =>
              r.values.any((v) => v.toString().toLowerCase().contains(query)),
        ))
          Card(
            child: SchoolActionTile(
              leading: const Icon(Icons.archive_outlined),
              title: Text(row['full_name'].toString()),
              subtitle: Text(
                "${row['admission_no']} • ${row['grade']}\nLeaving: ${row['leaving_date'] ?? 'Not recorded'}\nReason: ${row['leaving_reason'] ?? 'Not recorded'}",
              ),
              trailing: TextButton(
                onPressed: busy ? null : () => _restore(row),
                child: const Text('Restore'),
              ),
            ),
          ),
      ],
    ),
  );
}

Future<T?> _showStudentDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<T>(
    context: context,
    builder: builder,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
  );
  final result = await navigator.push<T>(route);
  await route.completed;
  return result;
}

class _EqualStudentStats extends StatelessWidget {
  final List<Widget> children;
  const _EqualStudentStats({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 650) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                children[i],
              ],
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: children[i]),
            ],
          ],
        );
      },
    );
  }
}
