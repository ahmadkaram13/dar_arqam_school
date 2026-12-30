import 'announcement_alerts.dart';
import 'academic_banner.dart';
import 'campus_controls.dart';
import 'student_documents_screen.dart';
import 'operations_screen.dart';
import 'results_screen.dart';
import 'notifications_screen.dart';
import '../services/school_reminder_service.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../services/supabase_service.dart';
import 'design_foundation.dart';

typedef _Row = Map<String, dynamic>;

Future<_Row> _call(String action, [_Row data = const {}]) async {
  final client = SupabaseService.client;
  final user = client.auth.currentUser?.id;
  if (user == null) throw StateError('Sign in required');
  final response = await client.rpc(
    'campus_hub_v1',
    params: {'p_action': action, 'p_data': data},
  );
  if (client.auth.currentUser?.id != user) throw StateError('Session changed');
  return Map<String, dynamic>.from(response as Map);
}

final _readChanges = StreamController<void>.broadcast();

void openSchoolHub(BuildContext context, {bool timetable = false}) {
  Navigator.push(context, campusRoute(SchoolHubScreen(timetable: timetable)));
}

// Only a revision is streamed. Always request authorized content from the RPC.
StreamSubscription<List<_Row>> _watchNotices(VoidCallback changed) {
  return SupabaseService.client
      .from('campus_notice_signal')
      .stream(primaryKey: ['school_id'])
      .listen(
        (_) => changed(),
        onError: (Object error) {
          debugPrint('Notice stream unavailable. Using periodic refresh.');
        },
      );
}

class CampusBell extends StatefulWidget {
  const CampusBell({super.key});
  @override
  State<CampusBell> createState() => _CampusBellState();
}

class _CampusBellState extends State<CampusBell> {
  late final StreamSubscription<void> readChanges;
  int noticeCount = 0;
  int reminderCount = 0;
  int get count => noticeCount + reminderCount;
  String? account;
  bool ready = false;
  int generation = 0;
  late final Timer timer;
  late final StreamSubscription<List<_Row>> subscription;

  @override
  void initState() {
    super.initState();
    refresh();
    readChanges = _readChanges.stream.listen((_) => refresh());
    subscription = _watchNotices(refresh);
    timer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (ModalRoute.isCurrentOf(context) == true) refresh();
    });
  }

  Future<void> refresh() async {
    final user = SupabaseService.client.auth.currentUser?.id;
    final request = ++generation;
    if (account != user) {
      if (mounted)
        setState(() {
          account = user;
          noticeCount = 0;
          reminderCount = 0;
          ready = false;
        });
    }
    if (user == null) return;
    int? nextNotices, nextReminders;
    try {
      final data = await _call('count');
      nextNotices = (data['count'] as num).toInt();
    } catch (_) {
      // Keep the last confirmed notice count.
    }
    try {
      nextReminders = await SchoolReminderService.count();
    } catch (_) {
      // Announcements remain available if reminder service is offline.
    }
    if (!mounted ||
        request != generation ||
        SupabaseService.client.auth.currentUser?.id != user)
      return;
    if (nextNotices == null && nextReminders == null) return;
    final next =
        (nextNotices ?? noticeCount) + (nextReminders ?? reminderCount);
    if (ready && next > count && ModalRoute.isCurrentOf(context) == true) {
      if ((nextNotices ?? noticeCount) > noticeCount) unawaited(showAnnouncementAlert());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('New school notifications'),
          action: SnackBarAction(
            label: 'View',
            onPressed: () {
              if (mounted) showInbox();
            },
          ),
        ),
      );
    }
    setState(() {
      noticeCount = nextNotices ?? noticeCount;
      reminderCount = nextReminders ?? reminderCount;
      ready = true;
    });
  }

  Future<void> showInbox() async {
    await Navigator.push(
      context,
      campusRoute(
        NotificationsScreen(
          openAnnouncements: (ctx) async {
            await Navigator.push(ctx, campusRoute(const SchoolHubScreen()));
          },
          announcementCount: () async =>
              ((await _call('count'))['count'] as num).toInt(),
        ),
      ),
    );
    if (mounted) await refresh();
  }

  @override
  void dispose() {
    subscription.cancel();
    readChanges.cancel();
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Notifications • $count unread',
    icon: Badge.count(
      count: count,
      isLabelVisible: count > 0,
      child: Icon(
        count > 0
            ? Icons.notifications_active_rounded
            : Icons.notifications_none_rounded,
      ),
    ),
    onPressed: showInbox,
  );
}

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _targets = {
  'school': 'Whole school',
  'teacher': 'Teachers',
  'student': 'Students',
  'class': 'Class',
};
String _clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class SchoolHubScreen extends StatefulWidget {
  const SchoolHubScreen({super.key, this.timetable = false});
  final bool timetable;
  @override
  State<SchoolHubScreen> createState() => _HubState();
}

class _HubState extends State<SchoolHubScreen> {
  late final StreamSubscription<List<_Row>> subscription;
  late final Timer fallback;
  bool pending = false;

  void changed() {
    if (!mounted) return;
    if (busy) {
      pending = true;
    } else {
      load();
    }
  }

  _Row? data;
  bool busy = false;
  String? error;
  String group = '';
  String teacher = '';
  bool unread = false;
  final _noticeSearch = TextEditingController();
  final _openNotices = <String>{};

  @override
  void dispose() {
    subscription.cancel();
    fallback.cancel();
    _noticeSearch.dispose();
    super.dispose();
  }

  void _clearNoticeFilters() => setState(() {
    _noticeSearch.clear();
    unread = false;
  });

  bool get admin => data?['admin'] == true;
  bool get canManageNotices =>
      admin && const {'owner', 'admin'}.contains(data?['role']);
  List<_Row> rows(String name) => List<_Row>.from(data?[name] ?? const []);
  Map<String, String> labels(String name) => {
    for (final row in rows(name)) row['id'] as String: row['label'] as String,
  };

  @override
  void initState() {
    super.initState();
    load();
    subscription = _watchNotices(changed);
    fallback = Timer.periodic(const Duration(seconds: 45), (_) {
      if (ModalRoute.isCurrentOf(context) == true) changed();
    });
  }

  Future<void> load([String action = 'view', _Row fields = const {}]) async {
    if (const {'publish', 'edit_notice', 'delete_notice'}.contains(action) &&
        !canManageNotices) {
      return;
    }
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await _call(action, fields);
      if (!mounted) return;
      if (action == 'read') {
        _readChanges.add(null);
        for (final n in rows('notices')) {
          if (n['id'] == fields['id']) n['read'] = true;
        }
      } else {
        data = response;
        if (!labels('classes').containsKey(group)) group = '';
        if (!labels('teachers').containsKey(teacher)) teacher = '';
      }
      if (action != 'view' && action != 'read') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == 'publish'
                  ? 'Notice published'
                  : action.endsWith('_notice')
                  ? 'Notice updated'
                  : 'Timetable updated',
            ),
          ),
        );
      }
    } catch (e) {
      data = null;
      error = e is PostgrestException && e.code == 'P0001'
          ? e.message
          : 'Unable to verify this request. Refresh before retrying.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (pending) {
          pending = false;
          changed();
        }
      }
    }
  }

  Widget select(
    String title,
    Map<String, String> options,
    String value,
    ValueChanged<String> change,
  ) => DropdownButtonFormField<String>(
    itemHeight: null,
    menuMaxHeight: 360,
    borderRadius: const BorderRadius.all(Radius.circular(14)),
    isDense: false,
    key: ValueKey('$title:$value'),
    initialValue: options.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: title),
    items: [
      for (final item in options.entries)
        DropdownMenuItem(value: item.key, child: Text(item.value, overflow: TextOverflow.ellipsis)),
    ],
    onChanged: (v) {
      if (v != null) change(v);
    },
  );

  Future<void> edit({bool notice = false, _Row? old}) async {
    final classes = labels('classes');
    final teachers = labels('teachers');
    var cls = old?['class_id'] as String? ?? group;
    var staff = old?['teacher'] as String? ?? (old == null ? teacher : '');
    var day = old?['weekday'] as int? ?? 1;
    var start = old?['beg'] as int? ?? 480;
    var end = old?['fin'] as int? ?? 525;
    var title = old?[notice ? 'title' : 'subject'] as String? ?? '';
    var body = old?['body'] as String? ?? '';
    var audience = old?['audience'] as String? ?? 'school';
    var pause = !notice && old != null && old['teacher'] == null;
    String? issue;
    final result = await showDialog<_Row>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) {
          Future<void> pick(bool first) async {
            final m = first ? start : end;
            final time = await showTimePicker(
              context: ctx,
              initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
            );
            if (time == null || !ctx.mounted) return;
            change(() {
              final value = time.hour * 60 + time.minute;
              if (first) {
                start = value;
              } else {
                end = value;
              }
            });
          }

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            actionsOverflowButtonSpacing: 8,
            scrollable: true,
            title: Text(
              notice
                  ? (old == null ? 'New announcement' : 'Edit announcement')
                  : 'Weekly period',
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 18,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (notice)
                    select(
                      'Audience',
                      _targets,
                      audience,
                      (v) => change(() => audience = v),
                    ),
                  if (!notice || audience == 'class')
                    select('Class', classes, cls, (v) => change(() => cls = v)),
                  if (!notice) ...[
                    select(
                      'Weekday',
                      {for (var i = 0; i < 7; i++) '${i + 1}': _days[i]},
                      '$day',
                      (v) => change(() => day = int.parse(v)),
                    ),
                    SwitchListTile(
                      title: const Text('Class break'),
                      value: pause,
                      onChanged: (v) => change(() {
                        pause = v;
                        if (!v && title == 'Break') title = '';
                      }),
                    ),
                    if (!pause)
                      select(
                        'Teacher',
                        teachers,
                        staff,
                        (v) => change(() => staff = v),
                      ),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () => pick(true),
                          child: Text('Start ${_clock(start)}'),
                        ),
                        TextButton(
                          onPressed: () => pick(false),
                          child: Text('End ${_clock(end)}'),
                        ),
                      ],
                    ),
                  ],
                  if (!pause)
                    TextFormField(
                      initialValue: title,
                      maxLength: notice ? 100 : 80,
                      decoration: InputDecoration(
                        labelText: notice ? 'Title' : 'Subject',
                      ),
                      onChanged: (v) => title = v,
                    ),
                  if (notice)
                    TextFormField(
                      initialValue: body,
                      maxLines: 4,
                      maxLength: 2000,
                      decoration: const InputDecoration(labelText: 'Message'),
                      onChanged: (v) => body = v,
                    ),
                  if (issue != null)
                    Text(
                      issue!,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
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
                  if ((!notice || audience == 'class') &&
                      !classes.containsKey(cls)) {
                    change(() => issue = 'Choose a class.');
                  } else if (!notice &&
                      !pause &&
                      !teachers.containsKey(staff)) {
                    change(
                      () => issue = 'Select an active teacher or instructor.',
                    );
                  } else if (!notice && start >= end) {
                    change(() => issue = 'End time must follow start time.');
                  } else if ((!pause && title.trim().isEmpty) ||
                      (notice && body.trim().isEmpty)) {
                    change(() => issue = 'Complete all text fields.');
                  } else {
                    Navigator.pop(ctx, <String, dynamic>{
                      'id': old?['id'] ?? const Uuid().v4(),
                      if (!notice || audience == 'class') 'class_id': cls,
                      if (notice) ...{
                        if (old != null) 'revision': old['revision'],
                        'audience': audience,
                        'title': title.trim(),
                        'body': body.trim(),
                      } else ...{
                        'term': data!['term'],
                        'weekday': day,
                        'beg': start,
                        'fin': end,
                        'subject': pause ? 'Break' : title.trim(),
                        if (!pause) 'teacher': staff,
                        if (old != null) 'revision': old['revision'],
                      },
                    });
                  }
                },
                child: Text(notice ? 'Review' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
    if (result == null || !mounted) return;
    if (notice) {
      final audienceName =
          classes[result['class_id']] ?? _targets[result['audience']];
      if (!await confirm(
        'Publish to $audienceName?',
        "${result['title']}\n\n${result['body']}",
        'Publish',
      )) {
        return;
      }
    }
    if (mounted) {
      await load(
        notice ? (old == null ? 'publish' : 'edit_notice') : 'save',
        result,
      );
    }
  }

  Future<bool> confirm(String title, String text, String action) async =>
      await showDialog<bool>(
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
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  String time(_Row row) =>
      "${_clock(row['beg'] as int)} – ${_clock(row['fin'] as int)}";

  Future<void> printWeek(List<_Row> list) async {
    try {
      final doc = pw.Document();
      final classes = labels('classes');
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (_) => [
            pw.Text('DAR-E-ARQAM SCHOOL   /   WEEKLY TIMETABLE'),
            pw.Text(data!['name'].toString()),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: ['Day', 'Time', 'Class', 'Subject', 'Teacher'],
              data: [
                for (final row in list)
                  [
                    _days[(row['weekday'] as int) - 1],
                    time(row).replaceAll('–', '-'),
                    classes[row['class_id']] ?? '-',
                    row['subject'],
                    row['teacher_name'] ?? '-',
                  ],
              ],
            ),
          ],
        ),
      );
      final bytes = await doc.save();
      await Printing.layoutPdf(
        name: 'Timetable.pdf',
        onLayout: (_) async => bytes,
      );
    } catch (_) {
      if (mounted) setState(() => error = 'Could not print timetable.');
    }
  }

  Widget week() {
    final classes = labels('classes');
    final teachers = labels('teachers');
    final list = rows('periods')
        .where(
          (r) =>
              (group.isEmpty || r['class_id'] == group) &&
              (teacher.isEmpty || r['teacher'] == teacher),
        )
        .toList();
    if (data!['term'] == null) {
      return const Center(child: Text('No active academic session.'));
    }
    if (classes.isEmpty) {
      return const Center(child: Text('No linked class available.'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AcademicBanner(
          icon: Icons.calendar_today_outlined,
          label: 'Weekly timetable',
          title: data!['name'].toString(),
          detail: '${list.length} periods and breaks shown',
        ),
        const SizedBox(height: 18),
        select(
          'Class',
          {'': 'All classes', ...classes},
          group,
          (v) => setState(() => group = v),
        ),
        if (teachers.isNotEmpty) ...[
          const SizedBox(height: 18),
          select(
            'Teacher',
            {'': 'All teachers and breaks', ...teachers},
            teacher,
            (v) => setState(() => teacher = v),
          ),
        ],
        const SizedBox(height: 16),
        if (admin)
          SchoolButton(label: 'Add period or break', onPressed: () => edit()),
        if (admin) const SizedBox(height: 14),
        if (list.isEmpty) const Text('No periods for this selection.'),
        if (list.isNotEmpty)
          OutlinedButton.icon(
            icon: const Icon(Icons.print),
            label: const Text('Print weekly timetable'),
            onPressed: () => printWeek(list),
          ),
        for (var day = 1; day <= 7; day++)
          if (list.any((r) => r['weekday'] == day)) ...[
            const SizedBox(height: 12),
            Text(
              _days[day - 1],
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final row in list.where((r) => r['weekday'] == day))
              Card(
                child: ListTile(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(time(row), style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      )),
                      const SizedBox(height: 4),
                      Text(row['subject'].toString()),
                    ],
                  ),
                  subtitle: Text(
                    [
                      classes[row['class_id']],
                      row['teacher_name'],
                    ].whereType<String>().join(' | '),
                  ),
                  trailing: admin
                      ? PopupMenuButton<String>(
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'remove',
                              child: Text('Remove'),
                            ),
                          ],
                          onSelected: (v) async {
                            if (v == 'edit') {
                              await edit(old: row);
                            } else if (await confirm(
                                  'Remove weekly period?',
                                  "${row['subject']} • ${time(row)}",
                                  'Remove',
                                ) &&
                                mounted) {
                              await load('remove', {
                                'term': data!['term'],
                                'id': row['id'],
                                'revision': row['revision'],
                              });
                            }
                          },
                        )
                      : null,
                ),
              ),
          ],
      ],
    );
  }

  String _noticeTime(String sent) {
    final parsed = DateTime.tryParse(sent);
    if (parsed == null) return 'Date unavailable';
    final local = parsed.toUtc().add(const Duration(hours: 5));
    final date = MaterialLocalizations.of(context).formatMediumDate(local);
    String two(int n) => n.toString().padLeft(2, '0');
    return '$date, ${two(local.hour)}:${two(local.minute)} PKT';
  }

  Widget inbox() {
    final classes = labels('classes');
    final notices = rows('notices');
    final count = notices.where((r) => r['read'] != true).length;
    final query = _noticeSearch.text.trim().toLowerCase();
    final list = notices.where((r) {
      final key = "${r['id']}-${r['revision']}";
      if (unread && r['read'] == true && !_openNotices.contains(key)) return false;
      return query.isEmpty ||
          "${r['title']} ${r['body']}".toLowerCase().contains(query);
    }).toList();
    final colors = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () => load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AcademicBanner(
            icon: Icons.notifications_outlined,
            label: 'School notices',
            title: '$count unread',
            detail: '${notices.length} announcements · Pull down to refresh',
          ),
          const SizedBox(height: 16),
          const AnnouncementAlerts(),
          if (canManageNotices)
            SchoolButton(
              label: 'New announcement',
              onPressed: () => edit(notice: true),
            ),
          if (canManageNotices) const SizedBox(height: 16),
          TextField(
            controller: _noticeSearch,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Search notices',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _noticeSearch.text.isEmpty ? null : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _noticeSearch.clear()),
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Unread only'),
            value: unread,
            onChanged: (v) => setState(() => unread = v),
          ),
          if (list.isEmpty)
            SchoolNotice(
              notices.isEmpty ? 'No announcements yet.'
                  : query.isNotEmpty ? 'No notices match your search.'
                  : 'All caught up. You have no unread notices.',
              icon: query.isEmpty ? Icons.drafts_outlined : Icons.search_off_rounded,
              clearFilters: unread || query.isNotEmpty ? _clearNoticeFilters : null,
            ),
          for (final row in list)
            Card(
              key: ValueKey("${row['id']}-${row['revision']}"),
              color: row['read'] == true ? colors.surface : colors.primaryContainer,
              child: ExpansionTile(
                initiallyExpanded: _openNotices.contains("${row['id']}-${row['revision']}"),
                textColor: colors.onSurface,
                collapsedTextColor: colors.onSurface,
                leading: Icon(
                  row['read'] == true
                      ? Icons.drafts_outlined
                      : Icons.mark_email_unread_outlined,
                ),
                title: Text(row['title'].toString(), style: TextStyle(
                  fontWeight: row['read'] == true ? FontWeight.w500 : FontWeight.w800,
                )),
                subtitle: Text(
                  "${classes[row['class_id']] ?? _targets[row['audience']]} • "
                  "${_noticeTime(row['sent'].toString())}",
                ),
                onExpansionChanged: (open) {
                  final key = "${row['id']}-${row['revision']}";
                  setState(() {
                    if (open) {
                      _openNotices.add(key);
                    } else {
                      _openNotices.remove(key);
                    }
                  });
                  if (open && row['read'] != true) {
                    load('read', {'id': row['id']});
                  }
                },
                children: [
                  if (row['edited'] != null) const Text('Edited'),
                  if (canManageNotices)
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () => edit(notice: true, old: row),
                          child: const Text('Edit'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final ok = await confirm(
                              'Delete announcement?',
                              "Remove ${row['title']} from all inboxes?",
                              'Delete',
                            );
                            if (ok && mounted) {
                              await load('delete_notice', {
                                'id': row['id'],
                                'revision': row['revision'],
                              });
                            }
                          },
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(row['body'].toString()),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = data?['role'] as String? ?? '';
    final modules = const {
      'owner',
      'admin',
      'teacher',
      'student',
      'parent',
    }.contains(role);
    return DefaultTabController(
      length: modules ? 3 : 2,
      initialIndex: widget.timetable ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('School hub'),
          actions: [
            const AppearanceMenu(),
            IconButton(
              tooltip: 'Refresh',
              onPressed: busy ? null : () => load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              const Tab(text: 'Notices'),
              const Tab(text: 'Timetable'),
              if (modules) const Tab(text: 'Modules'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 4,
                child: busy ? const SchoolProgress.line() : null,
              ),
              if (busy && data == null)
                const Expanded(child: SchoolSkeleton(label: 'Loading school hub')),
              if (error != null)
                Expanded(
                  child: ListView(
                    children: [CampusRetry(error!, () => load())],
                  ),
                ),
              if (data != null)
                Expanded(
                  child: AbsorbPointer(
                    absorbing: busy,
                    child: TabBarView(
                      children: [
                        inbox(),
                        week(),
                        if (modules)
                          CampusModules(
                            role: role,
                            results: () => Navigator.push(
                              context,
                              campusRoute(const ResultsScreen()),
                            ),
                            operations: () => Navigator.push(
                              context,
                              campusRoute(const OperationsScreen()),
                            ),
                            documents: () => Navigator.push(
                              context,
                              campusRoute(const StudentDocumentsScreen()),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

