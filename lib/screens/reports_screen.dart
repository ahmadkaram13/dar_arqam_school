import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'school_records.dart';
import 'school_finance.dart';
import 'class_management_screen.dart';
import '../services/supabase_service.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime _date = DateTime.now();
  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  @override
  Widget build(BuildContext context) => SchoolAuthGate(
    child: SchoolPage(
      title: 'Reports',
      child: StreamBuilder<List<SchoolStudent>>(
        stream: SchoolRecords.students(),
        builder: (context, studentSnapshot) {
          if (studentSnapshot.hasError) {
            return Center(
              child: Text('Student load failed: ${studentSnapshot.error}'),
            );
          }
          if (!studentSnapshot.hasData) {
            return const Center(child: SchoolProgress());
          }
          final students = studentSnapshot.data!;
          return StreamBuilder<Map<String, String>>(
            stream: SchoolRecords.attendance(_date),
            builder: (context, recordSnapshot) {
              if (recordSnapshot.hasError) {
                return Center(
                  child: Text(
                    'Attendance load failed: ${recordSnapshot.error}',
                  ),
                );
              }
              if (!recordSnapshot.hasData) {
                return const Center(child: SchoolProgress());
              }
              final values = recordSnapshot.data!;
              final present = students
                  .where((s) => values[s.id] == 'present')
                  .length;
              final absent = students
                  .where((s) => values[s.id] == 'absent')
                  .length;
              final marked = students
                  .where((s) => values.containsKey(s.id))
                  .length;
              final rate = marked == 0 ? 0.0 : present / marked;
              final grouped = <String, List<SchoolStudent>>{};
              for (final student in students) {
                grouped.putIfAbsent(student.grade, () => []).add(student);
              }
              final grades = grouped.keys.toList()..sort();
              return PageContent(
                title: 'School reports',
                subtitle:
                    '${DateFormat('dd MMM yyyy').format(_date)} · Attendance and financial records',
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: SchoolColors.ink,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.insert_chart_outlined_rounded,
                              color: SchoolColors.gold,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'SCHOOL PERFORMANCE',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 12),
                        Text(
                          'School at a glance',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Local student registrations and attendance activity',
                          style: TextStyle(color: Color(0xFFDCE8FB)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _selectDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      'Attendance date: ${DateFormat('dd MMM yyyy').format(_date)}',
                    ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth >= 750
                          ? (constraints.maxWidth - 24) / 3
                          : constraints.maxWidth;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: width,
                            child: MetricTile(
                              label: 'Registered students',
                              value: '${students.length}',
                              note: 'Live enrollments',
                              accent: SchoolColors.blue,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: MetricTile(
                              label: 'Attendance rate',
                              value: marked == 0
                                  ? 'N/A'
                                  : '${(rate * 100).toStringAsFixed(1)}%',
                              note: '$marked students marked',
                              accent: SchoolColors.gold,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: MetricTile(
                              label: 'Absent',
                              value: '$absent',
                              note: 'Selected attendance date',
                              accent: SchoolColors.red,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  _ReportPanel(
                    title: 'Attendance by class',
                    icon: Icons.fact_check_outlined,
                    child: grades.isEmpty
                        ? const Text('No registered classes yet.')
                        : Column(
                            children: [
                              for (final grade in grades)
                                _AttendanceBar(
                                  grade,
                                  (() {
                                    final list = grouped[grade]!;
                                    final markedList = list
                                        .where((s) => values.containsKey(s.id))
                                        .toList();
                                    return markedList.isEmpty
                                        ? 0.0
                                        : markedList
                                                  .where(
                                                    (s) =>
                                                        values[s.id] ==
                                                        'present',
                                                  )
                                                  .length /
                                              markedList.length;
                                  })(),
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 14),
                  _ReportPanel(
                    title: 'Daily attendance',
                    icon: Icons.auto_graph_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FinanceLine('Registered', '${students.length}'),
                        const SizedBox(height: 10),
                        _FinanceLine('Present', '$present'),
                        const SizedBox(height: 10),
                        _FinanceLine('Absent', '$absent'),
                        const SizedBox(height: 10),
                        _FinanceLine('Unmarked', '${students.length - marked}'),
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                          value: students.isEmpty
                              ? 0
                              : marked / students.length,
                          minHeight: 11,
                          color: SchoolColors.gold,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .primaryContainer,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _ReportPanel(
                    title: 'Student records',
                    icon: Icons.groups_outlined,
                    child: students.isEmpty
                        ? const Text('No students registered yet.')
                        : Column(
                            children: [
                              for (final student in students)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(student.name),
                                  subtitle: Text(
                                    '${student.id} · ${student.grade}',
                                  ),
                                  trailing: Text(switch (values[student.id]) {
                                    'present' => 'Present',
                                    'absent' => 'Absent',
                                    'late' => 'Late',
                                    'leave' => 'On leave',
                                    _ => 'Unmarked',
                                  }),
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 14),
                  _MonthlyFinanceReport(
                    month: DateTime(_date.year, _date.month),
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

class _ReportPanel extends StatelessWidget {
  const _ReportPanel({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE8A1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 21,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            child,
          ],
        ),
      ),
    );
  }
}

class _AttendanceBar extends StatelessWidget {
  const _AttendanceBar(this.grade, this.rate);
  final String grade;
  final double rate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(grade)),
              Text(
                '${(rate * 100).round()}%',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: rate,
              minHeight: 10,
              color: Theme.of(context).colorScheme.primary,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _FinanceLine extends StatelessWidget {
  const _FinanceLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _MonthlyFinanceReport extends StatefulWidget {
  const _MonthlyFinanceReport({required this.month});
  final DateTime month;
  @override
  State<_MonthlyFinanceReport> createState() => _MonthlyFinanceReportState();
}

class _MonthlyFinanceReportState extends State<_MonthlyFinanceReport> {
  late Future<List<int>> _data;
  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  void didUpdateWidget(covariant _MonthlyFinanceReport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.month != widget.month) _data = _load();
  }

  Future<List<int>> _load() async {
    final school = await SchoolClasses.school();
    final client = SupabaseService.client;
    final start = '${SchoolFinance.monthKey(widget.month)}-01';
    final end =
        '${SchoolFinance.monthKey(DateTime(widget.month.year, widget.month.month + 1))}-01';
    final invoices = await client
        .from('fee_invoices')
        .select('amount_due_pkr,paid_pkr')
        .eq('school_id', school)
        .eq('billing_month', start);
    final expenses = await client
        .from('expenses')
        .select('amount_pkr')
        .eq('school_id', school)
        .gte('expense_date', start)
        .lt('expense_date', end);
    int billed = 0, paid = 0, spent = 0;
    for (final row in invoices) {
      billed += (row['amount_due_pkr'] as num).toInt();
      paid += (row['paid_pkr'] as num).toInt();
    }
    for (final row in expenses) {
      spent += (row['amount_pkr'] as num).toInt();
    }
    return [billed, paid, spent, invoices.length];
  }

  @override
  Widget build(BuildContext context) => _ReportPanel(
    title: 'Monthly financial report',
    icon: Icons.account_balance_wallet_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(SchoolFinance.monthLabel(widget.month)),
        TextButton.icon(
          onPressed: () => setState(() => _data = _load()),
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh figures'),
        ),
        FutureBuilder<List<int>>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SchoolProgress.line();
            }
            if (snapshot.hasError) {
              return const Text(
                'Unable to load financial figures. Check connectivity and permissions.',
              );
            }
            final d = snapshot.data!;
            return Column(
              children: [
                _FinanceLine('Invoices issued', '${d[3]}'),
                _FinanceLine('Total billed', SchoolFinance.pkr(d[0])),
                _FinanceLine(
                  'Net paid on these invoices',
                  SchoolFinance.pkr(d[1]),
                ),
                _FinanceLine('Outstanding', SchoolFinance.pkr(d[0] - d[1])),
                _FinanceLine(
                  'Expenses in selected month',
                  SchoolFinance.pkr(d[2]),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Invoice balances include payments and reversals made on any date. These figures are not a cash-flow or profit statement.',
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
