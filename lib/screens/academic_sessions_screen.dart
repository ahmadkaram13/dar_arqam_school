import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/academic_session_controller.dart';
import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class AcademicSessionsScreen extends StatefulWidget {
  const AcademicSessionsScreen({super.key});

  @override
  State<AcademicSessionsScreen> createState() => _AcademicSessionsScreenState();
}

class _AcademicSessionsScreenState extends State<AcademicSessionsScreen> {
  late final AcademicSessionController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AcademicSessionController());
  }

  @override
  void dispose() {
    Get.delete<AcademicSessionController>();
    super.dispose();
  }

  void notify(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String displayDate(dynamic value) {
    final date = DateTime.tryParse(value.toString());

    if (date == null) return '-';

    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  Future<void> createSession() async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SessionEditor(controller: controller),
    );

    if (saved == true) {
      notify('Academic session created successfully');
    }
  }

  Future<void> editSession(Map<String, dynamic> row) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SessionEditor(controller: controller, existing: row),
    );
    if (saved == true) notify('Academic session updated successfully');
  }

  bool deleting = false;

  Future<void> deleteSession(Map<String, dynamic> row) async {
    if (deleting) return;
    setState(() => deleting = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete unused session?'),
          content: Text(
            'Delete ${row['name']}? Sessions containing records cannot be deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final school = await Get.find<AuthController>().getActiveSchoolId();
      await SupabaseService.client.rpc(
        'delete_unused_academic_session_v6',
        params: {'p_school_id': school, 'p_session_id': row['id']},
      );
      if (!mounted) return;
      await controller.loadSessions();
      notify('Academic session deleted');
    } catch (e) {
      notify(controller.message(e));
    } finally {
      if (mounted) setState(() => deleting = false);
    }
  }

  Future<void> _activateSession(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Activate session?'),
        content: Text(
          'Activate ${row['name']}? The previous session '
          'will become inactive. Existing student and '
          'financial records will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Activate'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await controller.activateSession(row['id'].toString());
      notify('Academic session activated successfully');
    } catch (e) {
      notify(controller.message(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolPage(
      title: 'Academic sessions',
      leading: const BackButton(),

      child: Obx(() {
        final active = controller.activeSession;
        final busy = controller.saving.value || deleting;
        final loading = controller.loading.value;

        return PageContent(
          title: 'Academic sessions',
          subtitle: 'Manage academic years and school history',
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: SchoolColors.ink,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: SchoolColors.gold,
                    size: 32,
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'CURRENT ACADEMIC SESSION',
                    style: TextStyle(
                      color: SchoolColors.gold,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    loading
                        ? 'Loading...'
                        : active?['name']?.toString() ?? 'No active session',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),

                  if (active != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${displayDate(active['start_date'])}'
                      ' - ${displayDate(active['end_date'])}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],

                  const SizedBox(height: 8),

                  const Text(
                    'Manage academic periods without '
                    'losing historical school records.',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: double.infinity,
                minHeight: 52,
              ),
              child: FilledButton.icon(
                onPressed: busy || loading ? null : createSession,
                icon: const Icon(Icons.add_circle_outline_rounded),
                label: const Text('Create Academic Session'),
                style: FilledButton.styleFrom(
                  backgroundColor: SchoolColors.blue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Session history',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                ),

                IconButton(
                  tooltip: 'Refresh sessions',
                  onPressed: loading || busy ? null : controller.loadSessions,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),

            if (loading) const SchoolProgress.line(),

            if (controller.error.value.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    controller.error.value,
                    style: const TextStyle(color: SchoolColors.red),
                  ),
                ),
              ),

            if (!loading &&
                controller.error.value.isEmpty &&
                controller.sessions.isEmpty)
              Card(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Icon(
                        Icons.event_busy_outlined,
                        size: 42,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      SizedBox(height: 14),
                      Text(
                        'No academic sessions yet',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Create your first academic session '
                        'to get started.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),

            ...controller.sessions.map((row) {
              final isActive = row['is_active'] == true;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: SchoolColors.blue.withValues(alpha: .08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.calendar_today_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Text(
                              row['name'].toString(),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),

                          Chip(
                            label: Text(isActive ? 'Active' : 'Inactive'),
                            backgroundColor: isActive
                                ? Colors.green.shade50
                                : Colors.grey.shade100,
                            labelStyle: TextStyle(
                              color: isActive
                                  ? SchoolColors.green
                                  : Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                            ),
                            side: BorderSide.none,
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      Text(
                        '${displayDate(row['start_date'])}'
                        ' - ${displayDate(row['end_date'])}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),

                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final actions = <Widget>[
                            OutlinedButton.icon(
                              onPressed: busy || loading
                                  ? null
                                  : () => editSession(row),
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit session'),
                            ),
                            if (!isActive) ...[
                              OutlinedButton.icon(
                                onPressed: busy || loading
                                    ? null
                                    : () => _activateSession(row),
                                icon: const Icon(Icons.check_circle_outline),
                                label: const Text('Set as active'),
                              ),
                              OutlinedButton.icon(
                                onPressed: busy || loading
                                    ? null
                                    : () => deleteSession(row),
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Delete unused'),
                              ),
                            ],
                          ];
                          final columns = constraints.maxWidth >= 650
                              ? actions.length
                              : 1;
                          final width =
                              (constraints.maxWidth - 12 * (columns - 1)) /
                              columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              for (final action in actions)
                                SizedBox(width: width, child: action),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      }),
    );
  }
}

class _SessionEditor extends StatefulWidget {
  final AcademicSessionController controller;

  final Map<String, dynamic>? existing;

  const _SessionEditor({required this.controller, this.existing});

  @override
  State<_SessionEditor> createState() => _SessionEditorState();
}

class _SessionEditorState extends State<_SessionEditor> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();

  DateTime? startDate;
  DateTime? endDate;

  bool busy = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    final row = widget.existing;
    if (row != null) {
      name.text = row['name'].toString();
      startDate = DateTime.tryParse(row['start_date'].toString());
      endDate = DateTime.tryParse(row['end_date'].toString());
    }
  }

  String sqlDate(DateTime date) => date.toIso8601String().split('T').first;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> pickDate(bool start) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: (start ? startDate : endDate) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected == null || !mounted) return;

    setState(() {
      if (start) {
        startDate = selected;
      } else {
        endDate = selected;
      }

      error = '';
    });
  }

  String dateLabel(DateTime? date) {
    if (date == null) return 'Select date';

    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  Future<void> save() async {
    if (busy || !formKey.currentState!.validate()) return;

    if (startDate == null || endDate == null) {
      setState(() => error = 'Select both session dates.');
      return;
    }

    if (!endDate!.isAfter(startDate!)) {
      setState(() {
        error = 'End date must be after start date.';
      });
      return;
    }

    setState(() {
      busy = true;
      error = '';
    });

    try {
      if (widget.existing == null) {
        await widget.controller.createSession(
          name: name.text,
          startDate: startDate!,
          endDate: endDate!,
        );
      } else {
        final school = await Get.find<AuthController>().getActiveSchoolId();
        await SupabaseService.client.rpc(
          'edit_academic_session_v6',
          params: {
            'p_school_id': school,
            'p_session_id': widget.existing!['id'],
            'p_name': name.text.trim(),
            'p_start_date': sqlDate(startDate!),
            'p_end_date': sqlDate(endDate!),
          },
        );
        if (mounted) await widget.controller.loadSessions();
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = widget.controller.message(e);
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Text(
          widget.existing == null
              ? 'New academic session'
              : 'Edit academic session',
        ),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),

        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Define the academic year and its '
                    'start and end dates. Dates of sessions containing records may be locked.',
                  ),

                  const SizedBox(height: 20),

                  TextFormField(
                    controller: name,
                    enabled: !busy,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Session name',
                      hintText: 'e.g. 2026-2027',
                      prefixIcon: Icon(Icons.school_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';

                      if (text.length < 3 || text.length > 80) {
                        return 'Enter a valid session name';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  const Text('Start date'),

                  const SizedBox(height: 6),

                  OutlinedButton.icon(
                    onPressed: busy ? null : () => pickDate(true),
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(dateLabel(startDate)),
                  ),

                  const SizedBox(height: 14),

                  const Text('End date'),

                  const SizedBox(height: 6),

                  OutlinedButton.icon(
                    onPressed: busy ? null : () => pickDate(false),
                    icon: const Icon(Icons.event_outlined),
                    label: Text(dateLabel(endDate)),
                  ),

                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 14),

                    Text(
                      error,
                      style: const TextStyle(
                        color: SchoolColors.red,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),

          FilledButton.icon(
            onPressed: busy ? null : save,
            icon: busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: SchoolProgress(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),

            label: Text(
              busy
                  ? 'Saving...'
                  : widget.existing == null
                  ? 'Create session'
                  : 'Save changes',
            ),
          ),
        ],
      ),
    );
  }
}
