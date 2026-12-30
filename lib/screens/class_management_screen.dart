import 'academic_banner.dart';
import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class SchoolClasses {
  static Future<String> school() =>
      Get.find<AuthController>().getActiveSchoolId();
  static String label(Map<String, dynamic> row) =>
      "${row['grade_name']} - Section ${row['section_name']}";
  static String compact(String value) => value
      .toLowerCase()
      .replaceAll('grade', '')
      .replaceAll('section', '')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
  static Future<List<Map<String, dynamic>>> load() async {
    final id = await school();
    final rows = await SupabaseService.client
        .from('classes')
        .select('id,grade_name,section_name')
        .eq('school_id', id)
        .order('grade_name')
        .order('section_name');
    return List<Map<String, dynamic>>.from(rows);
  }
}

class ClassManagementScreen extends StatefulWidget {
  const ClassManagementScreen({super.key});
  @override
  State<ClassManagementScreen> createState() => _ClassManagementScreenState();
}

class _ClassManagementScreenState extends State<ClassManagementScreen> {
  String _query = '';
  late Future<List<Map<String, dynamic>>> _rows;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _rows = SchoolClasses.load();
  }

  void _refresh() {
    if (mounted) setState(() => _rows = SchoolClasses.load());
  }

  Future<void> _add() async {
    setState(() => _busy = true);
    try {
      final data = await showDialog<Map<String, String>>(
        context: context,
        builder: (_) => const _ClassEditor(),
      );
      if (data == null || !mounted) return;
      final id = await SchoolClasses.school();
      await SupabaseService.client.from('classes').insert({
        ...data,
        'school_id': id,
      });
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Unable to create class: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SchoolPage(
    title: 'Class management',
    child: PageContent(
      title: 'Class management',
      subtitle: 'Create school classes and sections',
      children: [
        FilledButton.icon(
          onPressed: _busy ? null : _add,
          icon: const Icon(Icons.add),
          label: const Text('Add class'),
        ),
        TextButton(
          onPressed: _busy ? null : _refresh,
          child: const Text('Refresh'),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _rows,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: SchoolProgress());
            }
            if (snapshot.hasError) {
              return SchoolNotice(
                'Unable to load classes: ${snapshot.error}',
                error: true,
              );
            }
            final rows = snapshot.data ?? <Map<String, dynamic>>[];
            final visible = rows.where((row) =>
                SchoolClasses.label(row).toLowerCase().contains(_query)).toList();
            final grades = rows.map((r) => r['grade_name']).toSet().length;
            return Column(
              children: [
                AcademicBanner(
                  icon: Icons.class_outlined,
                  label: 'Class directory',
                  title: '${rows.length} class sections',
                  detail: '$grades grades · ${visible.length} matching sections',
                ),
                const SizedBox(height: 18),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    labelText: 'Find a grade or section',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 14),
                if (visible.isEmpty && rows.isNotEmpty)
                  const SchoolNotice('No matching classes.'),
                if (rows.isEmpty)
                  const SchoolNotice(
                    'No classes yet.',
                    icon: Icons.class_outlined,
                  ),
                for (final row in visible)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: SchoolColors.gold,
                        child: Icon(Icons.class_outlined, color: SchoolColors.ink),
                      ),
                      title: Text(SchoolClasses.label(row)),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _ClassEditor extends StatefulWidget {
  const _ClassEditor();
  @override
  State<_ClassEditor> createState() => _ClassEditorState();
}

class _ClassEditorState extends State<_ClassEditor> {
  final _form = GlobalKey<FormState>();
  final _grade = TextEditingController(),
      _section = TextEditingController(text: 'A');
  @override
  void dispose() {
    _grade.dispose();
    _section.dispose();
    super.dispose();
  }

  String? _required(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;
  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    actionsOverflowButtonSpacing: 8,
    scrollable: true,
    title: const Text('Add class'),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _grade,
            validator: _required,
            decoration: const InputDecoration(
              labelText: 'Grade',
              hintText: 'Grade 2',
            ),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _section,
            validator: _required,
            decoration: const InputDecoration(
              labelText: 'Section',
              hintText: 'A',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, {
              'grade_name': _grade.text.trim(),
              'section_name': _section.text.trim().toUpperCase(),
            });
          }
        },
        child: const Text('Create'),
      ),
    ],
  );
}
