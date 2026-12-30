import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';

import '../services/supabase_service.dart';
import 'campus_hub.dart';
import 'results_screen.dart';
import 'school_shell.dart';

typedef RowData = Map<String, dynamic>;

const modules = <String, String>{
  'subject': 'Subjects & teachers',
  'homework': 'Homework',
  'submission': 'Homework submissions',
  'material': 'Learning materials',
  'calendar': 'Academic calendar',
  'exam_schedule': 'Examination scheduling',
  'staff_attendance': 'Staff attendance',
  'leave': 'Leave requests',
  'book': 'Library books',
  'loan': 'Book issue & return',
  'vehicle': 'Transport vehicles',
  'route': 'Transport routes',
  'transport': 'Student transport',
  'admission': 'Admission inquiries',
  'message': 'Parent–teacher messages',
  'meeting': 'Meeting appointments',
  'discipline': 'Discipline records',
};
const roleModules = <String, List<String>>{
  'teacher': [
    'subject',
    'homework',
    'submission',
    'material',
    'calendar',
    'exam_schedule',
    'leave',
    'message',
    'meeting',
    'discipline',
  ],
  'parent': [
    'homework',
    'submission',
    'material',
    'calendar',
    'exam_schedule',
    'leave',
    'message',
    'meeting',
    'transport',
    'loan',
    'discipline',
  ],
  'student': [
    'homework',
    'submission',
    'material',
    'calendar',
    'exam_schedule',
    'leave',
    'transport',
    'loan',
    'discipline',
  ],
  'accountant': ['calendar', 'leave'],
};
const categories = {
  'Academics': [
    'subject',
    'homework',
    'submission',
    'material',
    'calendar',
    'exam_schedule',
  ],
  'People & communication': [
    'staff_attendance',
    'leave',
    'admission',
    'message',
    'meeting',
    'discipline',
  ],
  'Facilities': ['book', 'loan', 'vehicle', 'route', 'transport'],
};

List<RowData> _rows(dynamic value) => (value as List? ?? [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

Future<RowData> _rpc(String action, [RowData data = const {}]) async {
  final client = SupabaseService.client;
  final user = client.auth.currentUser?.id;
  if (user == null) throw StateError('Sign in required');
  final result = await client.rpc(
    'arqam_extensions_v1',
    params: {'p_action': action, 'p_data': data},
  );
  if (client.auth.currentUser?.id != user) throw StateError('Session changed');
  return Map<String, dynamic>.from(result as Map);
}

void openSchoolExtensions(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const SchoolExtensionsScreen()),
  );
}

class TeacherDashboardScreen extends StatelessWidget {
  const TeacherDashboardScreen({super.key});
  @override
  Widget build(BuildContext context) => SchoolPage(
    title: 'Teacher dashboard',
    child: SchoolExtensionsScreen(embedded: true),
  );
}

class SchoolExtensionsScreen extends StatefulWidget {
  const SchoolExtensionsScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<SchoolExtensionsScreen> createState() => _SchoolExtensionsState();
}

class _SchoolExtensionsState extends State<SchoolExtensionsScreen> {
  RowData data = {};
  bool busy = false;
  String? error;
  String? kind;
  String filter = '';
  String month = '';
  List<String> get allowed => List<String>.from(data['allowed'] ?? []);
  List<String> get writable => List<String>.from(data['writable'] ?? []);
  bool get admin => ['owner', 'admin'].contains(data['role']);
  bool get staff => admin || data['role'] == 'teacher';
  List<RowData> get records => _rows(data['records']);
  List<RowData> items(String k) =>
      records.where((x) => x['kind'] == k).toList();
  String label(String key, dynamic id) {
    if (id == null) return '';
    return _rows(data[key])
            .where((x) => x['id'] == id)
            .firstOrNull?['label']
            ?.toString() ??
        '';
  }

  String linked(dynamic id) =>
      records.where((x) => x['id'] == id).firstOrNull?['title']?.toString() ??
      '';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([String action = 'view', RowData fields = const {}]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = await _rpc(action, fields);
      if (!mounted) return;
      setState(() {
        data = value;
        if (kind != null && !allowed.contains(kind)) kind = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = 'Unable to complete request: ${e.toString().split('\n').first}';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void notify(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  void showKind(String k) {
    setState(() {
      kind = k;
      filter = '';
      month = '';
    });
  }

  Future<void> edit(String k, [RowData? previous]) async {
    final form = GlobalKey<FormState>();
    final values = <String, dynamic>{
      'kind': k,
      'id': previous?['id'] ?? const Uuid().v4(),
      if (previous != null) 'revision': previous['revision'],
    };
    String? fileName, fileData;
    String? issue;
    Widget field(
      String key,
      String title, {
      bool required = true,
      int max = 150,
      bool numeric = false,
      bool multiline = false,
    }) => TextFormField(
      initialValue: previous?[key]?.toString() ?? (numeric ? '0' : null),
      decoration: InputDecoration(labelText: title),
      maxLength: max,
      maxLines: multiline ? 3 : 1,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      validator: (v) {
        final x = (v ?? '').trim();
        if (required && x.isEmpty) return 'Required';
        if (x.length > max) return 'Too long';
        if (numeric) {
          final number = int.tryParse(x);
          if (number == null || number < 0)
            return 'Enter a non-negative whole number';
          values[key] = number;
        } else {
          values[key] = x;
        }
        return null;
      },
    );
    Widget choice(
      String key,
      String title,
      List<RowData> options, {
      bool required = true,
    }) {
      final selected = previous?[key]?.toString();
      return DropdownButtonFormField<String>(
        initialValue: options.any((x) => x['id'] == selected) ? selected : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: title),
        items: options
            .map(
              (x) => DropdownMenuItem<String>(
                value: x['id'].toString(),
                child: Text(
                  x['label'].toString(),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: (v) => values[key] = v,
        validator: (v) {
          if (required && v == null) return 'Select $title';
          values[key] = v;
          return null;
        },
      );
    }

    Widget date(String key, String title) => TextFormField(
      initialValue: previous?[key]?.toString() ?? data['today']?.toString(),
      decoration: InputDecoration(labelText: '$title (YYYY-MM-DD)'),
      validator: (v) {
        final x = (v ?? '').trim();
        final parsed = DateTime.tryParse(x);
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(x) ||
            parsed == null ||
            parsed.toIso8601String().substring(0, 10) != x)
          return 'Enter a valid date';
        values[key] = x;
        return null;
      },
    );
    List<RowData> refs(String type) =>
        items(type)
            .where((x) => x['status'] == 'active')
            .map((x) => {'id': x['id'], 'label': x['title']})
            .toList();
    final titles = {
      'subject': 'Subject name',
      'homework': 'Homework title',
      'submission': 'Submission title',
      'material': 'Resource title',
      'calendar': 'Event or holiday',
      'exam_schedule': 'Exam / subject',
      'staff_attendance': 'Attendance note',
      'leave': 'Leave reason',
      'book': 'Book title or accession group',
      'loan': 'Issue reference',
      'vehicle': 'Vehicle registration',
      'route': 'Route name',
      'transport': 'Transport reference',
      'admission': 'Applicant name',
      'message': 'Message subject',
      'meeting': 'Meeting topic',
      'discipline': 'Incident title',
    };
    final details = {
      'subject': 'Notes',
      'homework': 'Instructions',
      'submission': 'Answer / submission notes',
      'material': 'Description / syllabus',
      'calendar': 'Event details / reminder note',
      'exam_schedule': 'Room and time',
      'staff_attendance': 'Optional note',
      'leave': 'Reason and details',
      'book': 'Author / ISBN',
      'loan': 'Issue notes',
      'vehicle': 'Driver name and phone, capacity',
      'route': 'Stops and pickup timings',
      'transport': 'Pickup / drop-off details',
      'admission': 'Guardian contact, requested class',
      'message': 'Message',
      'meeting': 'Preferred time and agenda',
      'discipline': 'Complaint / warning and follow-up',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          scrollable: true,
          title: Text('${previous == null ? 'New' : 'Edit'} ${modules[k]}'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  field('title', titles[k] ?? 'Title'),
                  if ([
                    'subject',
                    'homework',
                    'material',
                    'exam_schedule',
                  ].contains(k))
                    choice('class_id', 'Class', _rows(data['classes'])),
                  if ([
                        'submission',
                        'discipline',
                        'loan',
                        'transport',
                      ].contains(k) ||
                      k == 'leave' &&
                          ['parent', 'student'].contains(data['role']))
                    choice('student_id', 'Student', _rows(data['students'])),
                  if (k == 'leave' && admin) ...[
                    choice(
                      'student_id',
                      'Student (optional)',
                      _rows(data['students']),
                      required: false,
                    ),
                    choice(
                      'staff_id',
                      'Staff (optional)',
                      _rows(data['staff']),
                      required: false,
                    ),
                  ],
                  if (k == 'subject')
                    choice(
                      'member_id',
                      'Teacher',
                      _rows(data['members'])
                          .where((x) => x['role'] == 'teacher')
                          .toList(),
                    ),
                  if (['message', 'meeting'].contains(k))
                    choice('member_id', 'Recipient', _rows(data['members'])),
                  if (['staff_attendance', 'exam_schedule'].contains(k))
                    choice(
                      'staff_id',
                      k == 'exam_schedule' ? 'Invigilator' : 'Staff member',
                      _rows(data['staff']),
                    ),
                  if (k == 'submission')
                    choice('related_id', 'Homework', refs('homework')),
                  if (k == 'loan') choice('related_id', 'Book', refs('book')),
                  if (k == 'route')
                    choice('related_id', 'Vehicle', refs('vehicle')),
                  if (k == 'transport')
                    choice('related_id', 'Route', refs('route')),
                  if ([
                    'homework',
                    'calendar',
                    'exam_schedule',
                    'leave',
                    'loan',
                    'meeting',
                  ].contains(k))
                    date(
                      'day',
                      {
                            'homework': 'Deadline',
                            'loan': 'Return due',
                            'leave': 'Start date',
                          }[k] ??
                          'Date',
                    ),
                  if (k == 'leave') date('end_day', 'End date'),
                  if (k == 'book' || k == 'transport')
                    field(
                      'amount',
                      k == 'book' ? 'Copies' : 'Monthly transport fee (PKR)',
                      max: 8,
                      numeric: true,
                    ),
                  if (k == 'staff_attendance')
                    choice('status', 'Status', [
                      for (final x in ['present', 'late', 'absent'])
                        {'id': x, 'label': x},
                    ]),
                  field(
                    'detail',
                    details[k] ?? 'Details',
                    required: [
                      'message',
                      'exam_schedule',
                      'homework',
                      'discipline',
                    ].contains(k),
                    max: 3500,
                    multiline: true,
                  ),
                  if (['homework', 'material', 'submission'].contains(k)) ...[
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final item = await FilePicker.pickFile(
                            type: FileType.custom,
                            allowedExtensions: ['pdf'],
                          );
                          if (item == null) return;
                          final length = await item.length();
                          if (length != null && length > 3 * 1024 * 1024) {
                            if (ctx.mounted)
                              setDialog(
                                () => issue = 'Choose a PDF under 3 MB',
                              );
                            return;
                          }
                          final bytes = BytesBuilder(copy: false);
                          await for (final chunk in item.readAsByteStream()) {
                            if (bytes.length + chunk.length > 3 * 1024 * 1024) {
                              if (ctx.mounted)
                                setDialog(
                                  () => issue = 'Choose a PDF under 3 MB',
                                );
                              return;
                            }
                            bytes.add(chunk);
                          }
                          if (!ctx.mounted) return;
                          final encoded = base64Encode(bytes.takeBytes());
                          if (!encoded.startsWith('JVBERi0')) {
                            setDialog(() => issue = 'Invalid PDF file');
                            return;
                          }
                          setDialog(() {
                            fileName = item.name;
                            fileData = encoded;
                            issue = null;
                          });
                        } catch (_) {
                          setDialog(() => issue = 'Unable to select file');
                        }
                      },
                      icon: const Icon(Icons.attach_file),
                      label: const Text('Attach PDF (optional)'),
                    ),
                    if (fileName != null ||
                        previous?['attachment_name'] != null)
                      Text(fileName ?? previous!['attachment_name'].toString()),
                  ],
                  if (issue != null)
                    Text(
                      issue!,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted)
      await load('save', {
        ...values,
        if (fileData != null) 'attachment_name': fileName,
        if (fileData != null) 'attachment_data': fileData,
      });
  }

  Future<void> transition(RowData item, String next) async {
    String feedback = '';
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Confirm $next'),
        content: next == 'checked'
            ? TextField(
                decoration: const InputDecoration(labelText: 'Feedback'),
                maxLength: 500,
                onChanged: (v) => feedback = v,
              )
            : Text('Update ${item['title']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (yes == true && mounted)
      await load('transition', {
        'kind': item['kind'],
        'id': item['id'],
        'revision': item['revision'],
        'status': next,
        'feedback': feedback,
      });
  }

  List<String> actions(RowData x) {
    final k = x['kind'], s = x['status'];
    if (k == 'submission' &&
        staff &&
        s == 'submitted' &&
        (admin ||
            items('homework').any(
              (h) => h['id'] == x['related_id'] && h['actor'] == data['user'],
            )))
      return ['checked'];
    if (k == 'leave' && admin && s == 'pending')
      return ['approved', 'rejected'];
    if (k == 'admission' && admin && ['inquiry', 'applied'].contains(s))
      return [if (s == 'inquiry') 'applied', 'approved', 'rejected'];
    if (k == 'meeting' && s == 'pending' && x['member_id'] == data['member'])
      return ['approved', 'rejected'];
    if (k == 'loan' && admin && s == 'issued') return ['returned'];
    if (['transport', 'subject'].contains(k) && admin && s == 'active')
      return ['inactive'];
    if (k == 'staff_attendance' &&
        admin &&
        ['present', 'late'].contains(s) &&
        x['check_out'] == null &&
        x['day'] == data['today'])
      return ['checked_out'];
    return [];
  }

  Future<void> attachment(RowData x) async {
    try {
      final result = await _rpc('attachment', {
        'kind': x['kind'],
        'id': x['id'],
      });
      final raw = result['data'] as String?;
      if (raw == null) {
        notify('No file attached');
        return;
      }
      await Printing.sharePdf(
        bytes: base64Decode(raw),
        filename: (result['name'] ?? 'attachment.pdf').toString(),
      );
    } catch (_) {
      notify('Unable to open attachment');
    }
  }

  Future<void> exportRecords(List<RowData> list) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(
            'Dar-e-Arqam School — ${modules[kind]}',
            style: pw.TextStyle(fontSize: 18),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['Title', 'Date', 'Status', 'Details'],
            data: list
                .map(
                  (x) => [
                    x['title'],
                    x['day'] ?? '',
                    x['status'],
                    recordDetails(x),
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  String recordDetails(RowData x) {
    final overdue =
        x['kind'] == 'loan' &&
        x['status'] == 'issued' &&
        x['day'].toString().compareTo(data['today'].toString()) < 0;
    return [
      x['detail'],
      if (['message', 'meeting', 'leave'].contains(x['kind']))
        'By: ${x['actor_name'] ?? 'School user'}',

      label('classes', x['class_id']),
      label('students', x['student_id']),
      label('members', x['member_id']),
      label('staff', x['staff_id']),
      x['related_title'] ?? linked(x['related_id']),
      if (x['kind'] == 'book') '${x['amount']} copies',
      if (x['kind'] == 'transport') 'PKR ${x['amount']} / month',
      if (x['day'] != null) x['day'],
      if (x['end_day'] != null) 'Until ${x['end_day']}',
      if (x['check_in'] != null) 'In: ${localTime(x['check_in'])}',
      if (x['check_out'] != null) 'Out: ${localTime(x['check_out'])}',
      if (overdue) 'OVERDUE',
    ].where((v) => v != null && v.toString().isNotEmpty).join(' • ');
  }

  String localTime(dynamic v) {
    final d = DateTime.tryParse(v.toString())
        ?.toUtc()
        .add(const Duration(hours: 5));
    return d == null ? '' : d.toIso8601String().substring(11, 16);
  }

  String clock(dynamic minute) {
    final m = (minute as num).toInt();
    return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }

  List<RowData> get upcoming =>
      records.where((x) {
          if (!['calendar', 'exam_schedule', 'homework'].contains(x['kind']))
            return false;
          final date = DateTime.tryParse(x['day']?.toString() ?? '');
          final today = DateTime.tryParse(data['today']?.toString() ?? '');
          return date != null &&
              today != null &&
              !date.isBefore(today) &&
              date.difference(today).inDays <= 7;
        }).toList()
        ..sort((a, b) => a['day'].toString().compareTo(b['day'].toString()));

  Widget hub() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (data['role'] == 'teacher') ...[
        Text(
          'Teacher dashboard',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(
          '${_rows(data['classes']).length} assigned classes  •  ${items('submission').where((x) => x['status'] == 'submitted').length} pending submissions',
        ),
        for (final c in _rows(data['classes']))
          ListTile(
            leading: const Icon(Icons.class_outlined),
            title: Text(c['label'].toString()),
          ),
        Text(
          'Today’s class timetable',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (_rows(data['lectures']).isEmpty)
          const ListTile(title: Text('No scheduled class periods')),
        for (final x in _rows(data['lectures']))
          ListTile(
            title: Text('${x['subject']} • ${x['class']}'),
            subtitle: Text('${clock(x['beg'])} – ${clock(x['fin'])}'),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => Navigator.pushNamed(context, '/attendance'),
              child: const Text('Attendance'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ResultsScreen()),
              ),
              child: const Text('Exams & marks'),
            ),
            OutlinedButton(
              onPressed: () => openSchoolHub(context, timetable: true),
              child: const Text('Timetable'),
            ),
          ],
        ),
      ],
      if ([
        'owner',
        'admin',
        'teacher',
        'student',
        'parent',
      ].contains(data['role']))
        Card(
          child: ListTile(
            leading: const Icon(Icons.assessment_outlined),
            title: const Text('Report cards'),
            subtitle: const Text(
              'Published marks and printable combined report',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CombinedReportCards()),
            ),
          ),
        ),
      for (final category in categories.entries)
        if (category.value.any(allowed.contains)) ...[
          const SizedBox(height: 18),
          Text(category.key, style: Theme.of(context).textTheme.titleMedium),
          for (final k in category.value.where(allowed.contains))
            Card(
              child: ListTile(
                title: Text(modules[k]!),
                subtitle: Text('${items(k).length} records'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showKind(k),
              ),
            ),
        ],
      if (upcoming.isNotEmpty)
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ListTile(
                leading: Icon(Icons.event_available_outlined),
                title: Text('Upcoming this week'),
              ),
              for (final x in upcoming.take(5))
                ListTile(
                  title: Text(x['title'].toString()),
                  subtitle: Text(x['day'].toString()),
                  onTap: () => showKind(x['kind'].toString()),
                ),
            ],
          ),
        ),
      if (admin)
        Card(
          child: ListTile(
            title: const Text('Module permissions'),
            subtitle: const Text('Enable or restrict modules by role'),
            leading: const Icon(Icons.admin_panel_settings_outlined),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ModulePermissionsScreen(),
              ),
            ),
          ),
        ),
    ],
  );
  Widget listing() {
    final k = kind!;
    final list = items(k)
        .where(
          (x) =>
              (filter.isEmpty ||
                  ('${x['title']} ${recordDetails(x)} ${x['status']}')
                      .toLowerCase()
                      .contains(filter.toLowerCase())) &&
              (month.isEmpty || x['day'].toString().startsWith(month)),
        )
        .toList();
    if ([
      'calendar',
      'exam_schedule',
      'homework',
      'staff_attendance',
    ].contains(k))
      list.sort((a, b) => a['day'].toString().compareTo(b['day'].toString()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => kind = null),
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                modules[k]!,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (writable.contains(k) && !(k == 'submission' && admin))
              FilledButton.icon(
                onPressed: busy ? null : () => edit(k),
                icon: const Icon(Icons.add),
                label: const Text('Add record'),
              ),
            if (list.isNotEmpty && admin)
              OutlinedButton.icon(
                onPressed: () => exportRecords(list),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Print list'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            labelText: 'Search records',
          ),
          onChanged: (v) => setState(() => filter = v),
        ),
        if (k == 'staff_attendance') ...[
          const SizedBox(height: 10),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Filter month (YYYY-MM)',
            ),
            onChanged: (v) => setState(() => month = v.trim()),
          ),
          Text(
            'Present: ${list.where((x) => x['status'] == 'present').length} • Late: ${list.where((x) => x['status'] == 'late').length} • Absent: ${list.where((x) => x['status'] == 'absent').length}',
          ),
        ],
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No records available.', textAlign: TextAlign.center),
          ),
        for (final x in list)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    x['title'].toString(),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    x['status'].toString().replaceAll('_', ' '),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  if (recordDetails(x).isNotEmpty) Text(recordDetails(x)),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (x['attachment_name'] != null)
                        TextButton(
                          onPressed: () => attachment(x),
                          child: const Text('Open PDF'),
                        ),
                      if (writable.contains(k) &&
                          [
                            'subject',
                            'homework',
                            'material',
                            'calendar',
                            'exam_schedule',
                            'book',
                            'vehicle',
                            'route',
                            'discipline',
                          ].contains(k) &&
                          (admin || x['actor'] == data['user']))
                        TextButton(
                          onPressed: busy ? null : () => edit(k, x),
                          child: const Text('Edit'),
                        ),
                      for (final a in actions(x))
                        TextButton(
                          onPressed: busy ? null : () => transition(x, a),
                          child: Text(
                            {
                                  'checked_out': 'Check out',
                                  'checked': 'Check submission',
                                  'approved': 'Approve',
                                  'rejected': 'Reject',
                                  'returned': 'Return',
                                  'applied': 'Mark applied',
                                  'inactive': 'Deactivate',
                                }[a] ??
                                a,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Card(
              child: ListTile(
                title: Text(error!),
                trailing: TextButton(
                  onPressed: busy ? null : () => load(),
                  child: const Text('Retry'),
                ),
              ),
            ),
          if (data.isNotEmpty) (kind == null ? hub() : listing()),
        ],
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(
        title: const Text('School modules'),
        actions: [
          IconButton(
            onPressed: busy ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: body,
          ),
        ),
      ),
    );
  }
}

class ModulePermissionsScreen extends StatefulWidget {
  const ModulePermissionsScreen({super.key});
  @override
  State<ModulePermissionsScreen> createState() => _ModulePermissionsState();
}

class _ModulePermissionsState extends State<ModulePermissionsScreen> {
  RowData data = {};
  String role = 'teacher';
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([String? kind, bool? enabled]) async {
    setState(() => busy = true);
    try {
      final v = await _rpc(
        kind == null ? 'view' : 'permission',
        kind == null ? {} : {'role': role, 'kind': kind, 'enabled': enabled},
      );
      if (mounted)
        setState(() {
          data = v;
          error = null;
        });
    } catch (e) {
      if (mounted)
        setState(() => error = 'Permission update failed. Please retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Module permissions')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Restrict access within the existing safe role boundaries. Turning on a module does not grant additional privileges.',
        ),
        DropdownButton<String>(
          value: role,
          items: [
            for (final r in ['teacher', 'student', 'parent', 'accountant'])
              DropdownMenuItem(value: r, child: Text(r)),
          ],
          onChanged: busy ? null : (v) => setState(() => role = v!),
        ),
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        if (data['role'] == 'owner' || data['role'] == 'admin')
          for (final e in modules.entries.where(
            (e) => roleModules[role]!.contains(e.key),
          ))
            SwitchListTile(
              title: Text(e.value),
              value: !_rows(data['permissions']).any(
                (x) =>
                    x['role'] == role &&
                    x['kind'] == e.key &&
                    x['enabled'] == false,
              ),
              onChanged: busy ? null : (v) => load(e.key, v),
            ),
      ],
    ),
  );
}

class CombinedReportCards extends StatefulWidget {
  const CombinedReportCards({super.key});
  @override
  State<CombinedReportCards> createState() => _CombinedReportCardsState();
}

class _CombinedReportCardsState extends State<CombinedReportCards> {
  late Future<RowData> data = fetch();
  String? student;
  String? term;
  Future<RowData> fetch() async {
    final c = SupabaseService.client;
    final user = c.auth.currentUser?.id;
    final v = await c.rpc(
      'school_results_v1',
      params: {'p_action': 'view', 'p_data': {}},
    );
    if (user == null || user != c.auth.currentUser?.id)
      throw StateError('Session changed');
    final result = Map<String, dynamic>.from(v as Map);
    final ranks = await _rpc('report_positions');
    if (user != c.auth.currentUser?.id) throw StateError('Session changed');
    result['positions'] = ranks['positions'];
    return result;
  }

  List<RowData> papers(RowData d, RowData s, String? t) => _rows(d['exams'])
      .where(
        (x) =>
            x['published'] == true &&
            x['term'] == t &&
            (x['scores'] as Map).containsKey(s['id']),
      )
      .toList();
  List<int> totals(List<RowData> rows, String id) => [
    rows.fold<int>(
      0,
      (a, x) =>
          a +
          (((x['scores'] as Map)[id]) is num
              ? ((x['scores'] as Map)[id] as num).toInt()
              : 0),
    ),
    rows.fold<int>(0, (a, x) => a + (x['maximum'] as num).toInt()),
  ];
  String grade(double percent) => percent >= 90
      ? 'A+'
      : percent >= 80
      ? 'A'
      : percent >= 70
      ? 'B'
      : percent >= 60
      ? 'C'
      : percent >= 50
      ? 'D'
      : percent >= 40
      ? 'E'
      : 'F';
  String summary(RowData d, RowData s, List<RowData> rows, String? t) {
    final n = totals(rows, s['id'].toString());
    if (n[1] == 0) return 'No published marks';
    final percent = n[0] / n[1] * 100;
    final position = _rows(d['positions'])
        .where((x) => x['student_id'] == s['id'] && x['term'] == t)
        .firstOrNull?['position'];
    return '${n[0]} / ${n[1]} • ${percent.toStringAsFixed(2)}% • Grade ${grade(percent)}${position != null ? ' • Position $position (published papers)' : ''}';
  }

  Future<void> printCard(
    RowData d,
    RowData s,
    List<RowData> rows,
    String? t,
  ) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(
            'DAR-E-ARQAM SCHOOL',
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('Combined report card'),
          pw.SizedBox(height: 16),
          pw.Text('${s['name']} — Admission # ${s['admission']}'),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['Subject', 'Exam', 'Marks', 'Total'],
            data: rows
                .map(
                  (x) => [
                    x['subject'],
                    x['title'],
                    (x['scores'] as Map)[s['id']],
                    x['maximum'],
                  ],
                )
                .toList(),
          ),
          pw.SizedBox(height: 12),
          pw.Text(summary(d, s, rows, t).replaceAll('•', '|')),
          pw.Text(
            'Grading: A+ 90, A 80, B 70, C 60, D 50, E 40; otherwise F. Absent counts as 0.',
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Report cards'),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: () => setState(() => data = fetch()),
        ),
      ],
    ),
    body: FutureBuilder<RowData>(
      future: data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snap.hasError)
          return const Center(child: Text('Unable to load published results.'));
        final d = snap.data!, students = _rows(d['students']);
        if (students.isEmpty)
          return const Center(child: Text('No linked students.'));
        final s =
            students.where((x) => x['id'] == student).firstOrNull ??
            students.first;
        final terms = _rows(d['exams'])
            .where(
              (x) =>
                  x['published'] == true &&
                  (x['scores'] as Map).containsKey(s['id']),
            )
            .map((x) => x['term'].toString())
            .toSet()
            .toList();
        final selected = terms.contains(term) ? term : terms.firstOrNull;
        final rows = papers(d, s, selected);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<String>(
              initialValue: s['id'].toString(),
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Student'),
              items: [
                for (final x in students)
                  DropdownMenuItem(
                    value: x['id'].toString(),
                    child: Text(
                      x['name'].toString(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() {
                student = v;
                term = null;
              }),
            ),
            if (terms.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey(s['id']),
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Academic session',
                ),
                items: [
                  for (final t in terms)
                    DropdownMenuItem(
                      value: t,
                      child: Text(
                        t == d['term']
                            ? 'Active session'
                            : 'Previous session ${t.substring(0, 8)}',
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => term = v),
              ),
            const SizedBox(height: 16),
            Text(
              summary(d, s, rows, selected),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final p in rows)
              Card(
                child: ListTile(
                  title: Text('${p['subject']} — ${p['title']}'),
                  subtitle: Text('${p['day']}'),
                  trailing: Text(
                    '${(p['scores'] as Map)[s['id']]} / ${p['maximum']}',
                  ),
                ),
              ),
            if (rows.isNotEmpty)
              FilledButton.icon(
                onPressed: () => printCard(d, s, rows, selected),
                icon: const Icon(Icons.print),
                label: const Text('Print report card'),
              ),
            const Text(
              'Grades: A+ ≥90%, A ≥80%, B ≥70%, C ≥60%, D ≥50%, E ≥40%, F below 40%. Absent = 0.',
            ),
          ],
        );
      },
    ),
  );
}
