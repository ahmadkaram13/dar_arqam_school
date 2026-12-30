import 'academic_banner.dart';
import 'school_theme.dart';
import 'campus_controls.dart';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../services/supabase_service.dart';
import 'school_finance.dart';
import 'design_foundation.dart';

typedef _Row = Map<String, dynamic>;

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});
  @override
  State<ResultsScreen> createState() => _ResultsState();
}

class _ResultsState extends State<ResultsScreen> {
  _Row data = {};
  bool busy = false;
  String? error;
  bool get admin => data['admin'] == true;
  List<_Row> rows(String key) => List<_Row>.from(data[key] ?? const []);

  @override
  void initState() {
    super.initState();
    run();
  }

  Future<void> run([String action = 'view', _Row args = const {}]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final client = SupabaseService.client;
      final user = client.auth.currentUser?.id;
      final result = await client.rpc(
        'school_results_v1',
        params: {'p_action': action, 'p_data': args},
      );
      if (user == null || user != client.auth.currentUser?.id) {
        throw StateError('Session changed');
      }
      data = Map<String, dynamic>.from(result as Map);
    } catch (e) {
      data = {};
      error = e is PostgrestException && e.code == 'P0001'
          ? e.message
          : 'Check school access and connection, then refresh.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirm(
    String action,
    String title,
    String text,
    _Row args,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await run(action, args);
  }

  Future<void> editPaper([_Row? paper]) async {
    final editing = paper != null;
    final user = SupabaseService.client.auth.currentUser?.id;
    final highest =
        (paper?['scores'] as Map?)?.values.whereType<int>().fold<int>(
          1,
          (a, b) => a > b ? a : b,
        ) ??
        1;
    final form = GlobalKey<FormState>();
    final values = <String, dynamic>{
      'term': data['term'],
      'id': paper?['id'] ?? const Uuid().v4(),
      if (editing) ...{
        'class_id': paper['class_id'],
        'revision': paper['revision'],
      },
    };
    const fields = {
      'title': 'Exam name',
      'subject': 'Subject',
      'day': 'Date (YYYY-MM-DD)',
      'maximum': 'Total marks',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: Text(editing ? 'Edit exam' : 'New exam paper'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 18,
            children: [
              if (editing)
                Text("Class: ${paper['class']}")
              else
                DropdownButtonFormField<String>(
                  itemHeight: null,
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  isDense: false,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Class'),
                  items: [
                    for (final c in rows('classes'))
                      DropdownMenuItem(
                        value: c['id'] as String,
                        child: Text(c['label'].toString()),
                      ),
                  ],
                  onChanged: (v) => values['class_id'] = v,
                  validator: (v) => v == null ? 'Choose a class' : null,
                ),
              for (final field in fields.entries)
                TextFormField(
                  initialValue: paper?[field.key]?.toString(),
                  keyboardType: field.key == 'maximum'
                      ? TextInputType.number
                      : TextInputType.text,
                  decoration: InputDecoration(labelText: field.value),
                  maxLength: field.key == 'subject' ? 80 : 100,
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return 'Required';
                    values[field.key] = text;
                    if (field.key == 'day') {
                      final date = DateTime.tryParse(text);
                      if (date == null ||
                          date.toIso8601String().split('T').first != text) {
                        return 'Invalid date';
                      }
                    }
                    if (field.key == 'maximum') {
                      final n = int.tryParse(text) ?? 0;
                      if (n < 1 || n > 10000) return 'Use 1–10000';
                      if (n < highest) return 'Highest saved mark is $highest';
                      values[field.key] = n;
                    }
                    return null;
                  },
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
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: Text(editing ? 'Save changes' : 'Create draft'),
          ),
        ],
      ),
    );
    if (ok != true ||
        !mounted ||
        user == null ||
        user != SupabaseService.client.auth.currentUser?.id) {
      return;
    }
    await run(editing ? 'edit' : 'create', values);
    if (mounted && error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            editing
                ? 'Exam updated.'
                : 'Draft created. Expand the exam to enter marks.',
          ),
        ),
      );
    }
  }

  Future<void> mark(_Row e, _Row student) async {
    final max = e['maximum'] as int;
    final old = e['scores'][student['id']];
    var input = old is int ? old.toString() : '';
    final key = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: Text("${student['name']} • ${e['subject']}"),
        content: Form(
          key: key,
          child: TextFormField(
            initialValue: input,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Marks out of $max'),
            onChanged: (v) => input = v,
            validator: (v) {
              final n = int.tryParse(v ?? '') ?? -1;
              return n < 0 || n > max ? 'Enter 0–$max' : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'Absent'),
            child: const Text('Absent'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(ctx, input);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (mounted && result != null) {
      await run('marks', {
        'id': e['id'],
        'revision': e['revision'],
        'student': student['id'],
        'score': result == 'Absent' ? result : int.parse(result),
      });
    }
  }

  String score(_Row e, _Row student) {
    final value = e['scores'][student['id']];
    if (value is! int) return value?.toString() ?? 'Pending';
    final max = e['maximum'] as int;
    return '$value / $max • ${(100 * value / max).toStringAsFixed(1)}%';
  }

  Future<void> enterClass(_Row paper) async {
    final roster = rows('students')
        .where((s) => s['class_id'] == paper['class_id'])
        .toList();
    final maximum = paper['maximum'] as int;
    final form = GlobalKey<FormState>();
    final edits = <String, dynamic>{};
    final original = paper['scores'] as Map;
    final user = SupabaseService.client.auth.currentUser?.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text("${paper['subject']} · ${paper['class']}"),
        content: SizedBox(
          width: 510,
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Enter 0–$maximum or A for absent. Leave blank to keep an existing mark.',
                ),
                for (final student in roster)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: TextFormField(
                      initialValue: original[student['id']] == 'Absent'
                          ? 'A'
                          : original[student['id']]?.toString() ?? '',
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText:
                            "${student['name']} · ${student['admission']}",
                        suffixText: '/ $maximum',
                      ),
                      validator: (raw) {
                        final v = raw!.trim().toUpperCase();
                        if (v.isEmpty || v == 'A') return null;
                        final n = int.tryParse(v);
                        return n == null || n < 0 || n > maximum
                            ? 'Enter 0–$maximum or A'
                            : null;
                      },
                      onSaved: (raw) {
                        final v = raw!.trim().toUpperCase();
                        if (v.isEmpty) return;
                        final score = v == 'A' ? 'Absent' : int.parse(v);
                        if (original[student['id']] != score) {
                          edits[student['id'] as String] = score;
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              Navigator.pop(ctx, true);
            },
            child: const Text('Save draft marks'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true || user == null || busy) return;
    if (edits.isNotEmpty) {
      await run('class_marks', {
        'id': paper['id'],
        'revision': paper['revision'],
        'scores': edits,
      });
    }
    if (!mounted || error != null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          edits.isEmpty
              ? 'No changed marks.'
              : '${edits.length} marks saved. An admin must publish the results.',
        ),
      ),
    );
  }

  Widget exam(_Row e) {
    final published = e['published'] == true;
    final active = e['term'] == data['term'];
    return Card(
      child: ExpansionTile(
        key: PageStorageKey(e['id']),
        title: Text("${e['title']} • ${e['subject']}"),
        subtitle: Text(
          "${e['class']} • ${e['day']} • ${published ? 'Published' : 'Draft'}",
        ),
        children: [
          if (published && active && !admin)
            const SchoolNotice(
              'Ask an admin to withdraw published results before editing.',
            ),
          if (!published && active && data['staff'] == true)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : () => editPaper(e),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit exam'),
                ),
                FilledButton.icon(
                  onPressed: busy ? null : () => enterClass(e),
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Enter / edit marks'),
                ),
              ],
            ),
          for (final s in rows('students'))
            if (published
                ? e['scores'].containsKey(s['id']) == true
                : s['class_id'] == e['class_id'])
              ListTile(
                title: Text("${s['name']} • ${s['admission']}"),
                subtitle: Text(score(e, s)),
                trailing: !published && active
                    ? IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Enter marks',
                        onPressed: () => mark(e, s),
                      )
                    : null,
              ),
          if (admin && active)
            OutlinedButton(
              onPressed: () => confirm(
                published ? 'withdraw' : 'publish',
                published ? 'Withdraw paper?' : 'Publish results?',
                published
                    ? 'Hide this paper from families and reopen grading.'
                    : 'Students and linked parents will see their own results.',
                {'id': e['id'], 'revision': e['revision']},
              ),
              child: Text(published ? 'Withdraw' : 'Publish results'),
            ),
        ],
      ),
    );
  }

  Widget family(_Row s) {
    final attendance = s['attendance'] as Map;
    final papers = rows('exams')
        .where((e) => e['scores'].containsKey(s['id']) == true);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${s['name']} • ${s['admission']}",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              "Outstanding through this month: ${SchoolFinance.pkr(s['balance'] as num)}",
            ),
            Text(
              "This month • Present ${attendance['present'] ?? 0} • Absent ${attendance['absent'] ?? 0} • Leave ${attendance['leave'] ?? 0}",
            ),
            const Divider(),
            if (papers.isEmpty) const SchoolNotice('No published results yet.'),
            for (final e in papers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text("${e['title']} • ${e['subject']}"),
                subtitle: Text("${e['day']} • ${score(e, s)}"),
              ),
          ],
        ),
      ),
    );
  }

  Widget links(_Row parent) {
    final identity = "${parent['name']} • ${parent['email'] ?? parent['id']}";
    return ExpansionTile(
      title: Text(identity),
      children: [
        for (final s in rows('students'))
          Builder(
            builder: (_) {
              final linked = (s['parents'] as List).contains(parent['id']);
              final name = "${s['name']} • ${s['admission']}";
              return SchoolActionTile(
                title: Text(name),
                trailing: TextButton(
                  onPressed: () => confirm(
                    linked ? 'unlink' : 'link',
                    linked ? 'Remove access?' : 'Grant parent access?',
                    "$identity\n$name\n${linked ? 'Remove access to this child.' : 'Verify guardianship before sharing attendance, results, class notices and fee balances.'}",
                    {'student': s['id'], 'parent': parent['id']},
                  ),
                  child: Text(linked ? 'Unlink' : 'Link'),
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(data['role'] == 'parent' ? 'Parent portal' : 'Examinations'),
      actions: [
        IconButton(
          onPressed: busy ? null : () => run(),
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: AbsorbPointer(
        absorbing: busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SizedBox(
              height: 4,
              child: busy ? const SchoolProgress.line() : null,
            ),
            if (error != null) CampusRetry(error!, () => run()),
            if (data['staff'] == true) ...[
              AcademicBanner(
                icon: Icons.assignment_outlined,
                label: 'Examinations',
                title: "${rows('exams').length} exam papers",
                detail: "${rows('classes').length} classes available",
              ),
              const SizedBox(height: 16),
              if (data['term'] == null)
                const Text('Activate an academic session first.')
              else if (rows('classes').isNotEmpty)
                SchoolButton(
                  label: 'New exam paper',
                  onPressed: busy ? null : () => editPaper(),
                ),
              if (admin) ...[
                ExpansionTile(
                  title: const Text('Parent access'),
                  children: [
                    if (rows('parents').isEmpty)
                      const ListTile(
                        title: Text('No active parent memberships.'),
                      ),
                    for (final p in rows('parents')) links(p),
                  ],
                ),
              ],
              if (!admin && rows('classes').isEmpty)
                const SchoolNotice('No assigned classes.'),
              if (rows('exams').isEmpty)
                const SchoolNotice('No exam papers yet.'),
              for (final e in rows('exams')) exam(e),
            ] else if (data.isNotEmpty) ...[
              if (rows('students').isEmpty)
                const SchoolNotice(
                  'No linked students. Ask the school admin to check your account.',
                ),
              for (final s in rows('students')) family(s),
            ],
          ],
        ),
      ),
    ),
  );
}
