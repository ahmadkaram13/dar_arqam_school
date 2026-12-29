import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import 'school_records.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class StudentPromotionScreen extends StatefulWidget {
  const StudentPromotionScreen({super.key});
  @override
  State<StudentPromotionScreen> createState() => _StudentPromotionScreenState();
}

class _StudentPromotionScreenState extends State<StudentPromotionScreen> {
  final _search = TextEditingController();
  final _selected = <String>{};
  List<Map<String, dynamic>> _sessions = [],
      _classes = [],
      _students = [],
      _history = [];
  String? _school,
      _sourceSession,
      _targetSession,
      _sourceClass,
      _targetClass,
      _error;
  bool _loading = true, _saving = false, _showHistory = false;
  String _text(Map<String, dynamic> row, String key) =>
      row[key]?.toString() ?? '';
  String _label(Map<String, dynamic> row) =>
      '${row['grade_name']} - Section ${row['section_name']}';
  String _classLabel(String? id) =>
      _classes.where((r) => r['id'] == id).map(_label).firstOrNull ??
      'Not selected';
  String _sessionLabel(String? id) =>
      _sessions
          .where((r) => r['id'] == id)
          .map((r) => _text(r, 'name'))
          .firstOrNull ??
      'Not selected';
  Map<String, dynamic>? get _target =>
      _sessions.where((r) => r['id'] == _targetSession).firstOrNull;
  List<Map<String, dynamic>> get _priorSessions => _target == null
      ? []
      : _sessions
            .where(
              (r) =>
                  _text(
                    r,
                    'end_date',
                  ).compareTo(_text(_target!, 'start_date')) <
                  0,
            )
            .toList();
  Set<String> get _completed => _history
      .where(
        (r) =>
            r['target_session_id'] == _targetSession &&
            r['reversed_at'] == null,
      )
      .map((r) => _text(r, 'student_id'))
      .toSet();
  List<Map<String, dynamic>> get _eligible {
    final completed = _completed;
    return _students
        .where(
          (r) =>
              r['class_id'] == _sourceClass &&
              _sourceClass != null &&
              !completed.contains(_text(r, 'id')) &&
              r['admission_session_id'] != _targetSession,
        )
        .toList();
  }

  List<Map<String, dynamic>> get _visible {
    final q = _search.text.trim().toLowerCase();
    return _eligible
        .where(
          (r) => '${r['full_name']} ${r['admission_no']}'
              .toLowerCase()
              .contains(q),
        )
        .toList();
  }

  bool get _busy => _loading || _saving;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<String> _schoolId() => Get.find<AuthController>().getActiveSchoolId();
  Future<List<Map<String, dynamic>>> _pages(
    String table,
    String columns,
    String school, {
    bool activeStudents = false,
  }) async {
    final out = <Map<String, dynamic>>[];
    for (var offset = 0; ; offset += 100) {
      final query = SupabaseService.client
          .from(table)
          .select(columns)
          .eq('school_id', school);
      final filtered = activeStudents
          ? query.isFilter('deleted_at', null)
          : query;
      final page = await filtered.order('id').range(offset, offset + 99);
      out.addAll(List<Map<String, dynamic>>.from(page));
      if (page.length < 100) return out;
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _selected.clear();
    });
    try {
      final school = await _schoolId();
      final data = await Future.wait([
        _pages(
          'academic_sessions',
          'id,name,start_date,end_date,is_active',
          school,
        ),
        _pages('classes', 'id,grade_name,section_name', school),
        _pages(
          'students',
          'id,full_name,admission_no,class_id,grade,version,admission_session_id',
          school,
          activeStudents: true,
        ),
        _pages(
          'student_promotion_history',
          'id,student_id,admission_no,source_session_id,target_session_id,source_grade,target_grade,action,created_at,reversed_at,reversal_reason',
          school,
        ),
      ]);
      if (!mounted) return;
      if (school != await _schoolId()) {
        throw StateError('School changed. Reopen this page.');
      }
      if (!mounted) return;
      setState(() {
        _school = school;
        _sessions = data[0];
        _classes = data[1];
        _students = data[2];
        _history = data[3];
        _sessions.sort(
          (a, b) => _text(b, 'start_date').compareTo(_text(a, 'start_date')),
        );
        _classes.sort((a, b) => _label(a).compareTo(_label(b)));
        _students.sort(
          (a, b) => _text(a, 'full_name').compareTo(_text(b, 'full_name')),
        );
        _history.sort(
          (a, b) => _text(b, 'created_at').compareTo(_text(a, 'created_at')),
        );
        _targetSession = _sessions
            .where((r) => r['is_active'] == true)
            .map((r) => _text(r, 'id'))
            .firstOrNull;
        if (!_priorSessions.any((r) => r['id'] == _sourceSession)) {
          _sourceSession = _priorSessions.length == 1
              ? _text(_priorSessions.single, 'id')
              : null;
        }
        if (!_classes.any((r) => r['id'] == _sourceClass)) _sourceClass = null;
        if (!_classes.any((r) => r['id'] == _targetClass)) _targetClass = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _notify(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _promote() async {
    if (_busy ||
        _error != null ||
        _selected.isEmpty ||
        _sourceSession == null ||
        _targetSession == null ||
        _sourceClass == null ||
        _targetClass == null) {
      return;
    }
    final ids = <String, int>{
      for (final r in _eligible)
        if (_selected.contains(_text(r, 'id')))
          _text(r, 'id'): (r['version'] as num).toInt(),
    };
    if (ids.length != _selected.length) {
      _notify('Selection changed. Refresh and retry.');
      return;
    }
    final retained = _sourceClass == _targetClass;
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(retained ? 'Confirm retention' : 'Confirm promotion'),
        content: Text(
          '${ids.length} student(s)\n${_sessionLabel(_sourceSession)} → ${_sessionLabel(_targetSession)}\n${_classLabel(_sourceClass)} → ${_classLabel(_targetClass)}\n\nConfirm the students actually attended the selected source session. Existing fees and attendance are not rewritten.',
        ),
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
    if (approved != true || !mounted) return;
    setState(() => _saving = true);
    try {
      if (_school != await _schoolId()) {
        throw StateError('School changed. Reopen this page.');
      }
      final result = await SupabaseService.client.rpc(
        'promote_students_v6',
        params: {
          'p_school_id': _school,
          'p_source_session': _sourceSession,
          'p_target_session': _targetSession,
          'p_source_class': _sourceClass,
          'p_target_class': _targetClass,
          'p_students': ids,
        },
      );
      if (!mounted) return;
      _notify(
        '$result student(s) ${retained ? 'retained' : 'promoted'} successfully.',
      );
      await _syncAndReload();
    } catch (e) {
      _notify('Promotion failed: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _syncAndReload() async {
    try {
      await SchoolRecords.syncNow();
    } catch (e) {
      _notify('Saved online; local synchronization needs attention: $e');
    }
    if (mounted) await _load();
  }

  Future<void> _reverse(Map<String, dynamic> row) async {
    if (_busy || _error != null) return;
    var reason = '';
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Correct promotion'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Restore the original class assignment? Existing invoices and attendance will not be changed.',
            ),
            const SizedBox(height: 12),
            TextField(
              maxLength: 500,
              maxLines: 3,
              onChanged: (v) => reason = v,
              decoration: const InputDecoration(labelText: 'Correction reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm correction'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    if (reason.trim().length < 3) {
      _notify('Enter a correction reason of at least 3 characters.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_school != await _schoolId()) {
        throw StateError('School changed. Reopen this page.');
      }
      await SupabaseService.client.rpc(
        'reverse_promotion_v6',
        params: {
          'p_school_id': _school,
          'p_history_id': row['id'],
          'p_reason': reason.trim(),
        },
      );
      _notify('Promotion corrected. Original history retained.');
      await _syncAndReload();
    } catch (e) {
      _notify('Correction failed: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _partitions(List<Widget> children, {int columns = 2}) => LayoutBuilder(
    builder: (context, c) {
      final n = c.maxWidth >= 800 ? columns : (c.maxWidth >= 450 ? 2 : 1);
      final count = n > children.length ? children.length : n;
      final width = (c.maxWidth - 12 * (count - 1)) / count;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
  Widget _stat(String label, int value, IconData icon) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(label),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    ),
  );
  Widget _dropdown(
    String label,
    String? value,
    List<Map<String, dynamic>> rows,
    String Function(Map<String, dynamic>) display,
    ValueChanged<String?> change,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label:$value:${rows.length}'),
    initialValue: rows.any((r) => r['id'] == value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: [
      for (final r in rows)
        DropdownMenuItem(
          value: _text(r, 'id'),
          child: Text(display(r), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: _busy || _error != null ? null : change,
  );
  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final canSubmit =
        !_busy &&
        _error == null &&
        _sourceSession != null &&
        _targetSession != null &&
        _sourceClass != null &&
        _targetClass != null &&
        _selected.isNotEmpty;
    final history = _history
        .where(
          (r) =>
              r['target_session_id'] == _targetSession &&
              r['reversed_at'] == null,
        )
        .toList();
    return SchoolPage(
      title: 'Student promotion',
      leading: const BackButton(),
      action: IconButton(
        tooltip: 'Refresh',
        onPressed: _busy ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
      child: PageContent(
        title: 'Student promotion',
        subtitle: 'Move students between academic sessions while preserving their records',
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: SchoolColors.ink,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.school_outlined,
                  color: SchoolColors.gold,
                  size: 36,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Destination academic session',
                        style: TextStyle(color: Colors.white70),
                      ),
                      Text(
                        _sessionLabel(_targetSession),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _partitions([
            _stat('Active students', _students.length, Icons.groups_outlined),
            _stat(
              'Promoted',
              history.where((r) => r['action'] == 'promoted').length,
              Icons.trending_up,
            ),
            _stat(
              'Retained',
              history.where((r) => r['action'] == 'retained').length,
              Icons.repeat,
            ),
            _stat('Selected', _selected.length, Icons.checklist),
          ], columns: 4),
          const SizedBox(height: 16),
          if (_busy) const SchoolProgress.line(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          _partitions([
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => setState(() => _showHistory = false),
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Promotion workspace'),
            ),
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => setState(() => _showHistory = true),
              icon: const Icon(Icons.history),
              label: const Text('Promotion history'),
            ),
          ]),
          const SizedBox(height: 16),
          if (_showHistory) ...[
            const Text(
              'Academic progression history',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (_history.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No promotion records yet.'),
              ),
            for (final r in _history)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Admission: ${r['admission_no']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${_sessionLabel(_text(r, 'source_session_id'))} → ${_sessionLabel(_text(r, 'target_session_id'))}',
                      ),
                      Text('${r['source_grade']} → ${r['target_grade']}'),
                      Text(
                        r['reversed_at'] != null
                            ? 'Corrected: ${r['reversal_reason']}'
                            : 'Status: ${r['action']}',
                      ),
                      if (r['reversed_at'] == null &&
                          r['target_session_id'] == _targetSession)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _busy || _error != null
                                ? null
                                : () => _reverse(r),
                            icon: const Icon(Icons.undo),
                            label: const Text('Correct promotion'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ] else if (_loading) ...[
            const LinearProgressIndicator(),
          ] else if (_error == null && _priorSessions.isEmpty) ...[
            Text(
              _targetSession == null
                  ? 'Activate the destination academic session first.'
                  : 'No earlier session ends before ${_text(_target!, 'start_date')}. '
                    'If students are finishing ${_sessionLabel(_targetSession)}, '
                    'activate the next session when the school is ready. '
                    'For missing history, add the actual previous session.',
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _busy ? null : () async {
                await Navigator.pushNamed(context, '/academic-sessions');
                if (mounted) await _load();
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('Manage academic sessions'),
            ),
          ] else if (_error == null) ...[
            _partitions([
              _dropdown(
                'Source academic session',
                _sourceSession,
                _priorSessions,
                (r) => _text(r, 'name'),
                (v) => setState(() {
                  _sourceSession = v;
                  _selected.clear();
                }),
              ),
              _dropdown(
                'Current class',
                _sourceClass,
                _classes,
                _label,
                (v) => setState(() {
                  _sourceClass = v;
                  _selected.clear();
                }),
              ),
            ]),
            if (_sourceSession == null)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Select the session these students attended first.'),
              ),
            const SizedBox(height: 16),
            _partitions([
              _dropdown(
                'Destination class',
                _targetClass,
                _classes,
                _label,
                (v) => setState(() => _targetClass = v),
              ),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Search students',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            const Text(
              'Choose the same class to retain students. Select up to 100 students per transaction.',
            ),
            const SizedBox(height: 12),
            _partitions([
              OutlinedButton.icon(
                onPressed: _busy || visible.isEmpty
                    ? null
                    : () => setState(() {
                        _selected.addAll(
                          visible
                              .map((r) => _text(r, 'id'))
                              .where((id) => !_selected.contains(id))
                              .take(100 - _selected.length),
                        );
                      }),
                icon: const Icon(Icons.select_all),
                label: const Text('Select visible (up to 100)'),
              ),
              OutlinedButton.icon(
                onPressed: _busy || _selected.isEmpty
                    ? null
                    : () => setState(_selected.clear),
                icon: const Icon(Icons.clear),
                label: const Text('Clear selection'),
              ),
            ]),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No eligible students in the selected class.'),
              ),
            for (final r in visible)
              Card(
                child: CheckboxListTile(
                  value: _selected.contains(_text(r, 'id')),
                  onChanged: _busy
                      ? null
                      : (v) => setState(() {
                          final id = _text(r, 'id');
                          if (v == true && _selected.length < 100) {
                            _selected.add(id);
                          } else if (v == false) {
                            _selected.remove(id);
                          }
                        }),
                  title: Text(_text(r, 'full_name')),
                  subtitle: Text('${r['admission_no']} • ${r['grade']}'),
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canSubmit ? _promote : null,
                icon: const Icon(Icons.arrow_forward),
                label: Text(
                  '${_sourceClass == _targetClass && _sourceClass != null ? 'Retain' : 'Promote'} ${_selected.length} student(s)',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
