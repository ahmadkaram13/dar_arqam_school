import 'dashboard_funds_summary.dart';

import 'package:flutter/material.dart';

import 'school_shell.dart';
import 'school_theme.dart';
import 'school_records.dart';
import 'school_finance.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final month = SchoolFinance.monthKey(today);

    return SchoolAuthGate(
      child: StreamBuilder<List<SchoolStudent>>(
        stream: SchoolRecords.students(),
        builder: (context, studentSnapshot) {
          if (studentSnapshot.hasError) {
            return _errorPage(
              'Unable to load students: ${studentSnapshot.error}',
            );
          }

          if (!studentSnapshot.hasData) {
            return _loadingPage();
          }

          final students = studentSnapshot.data!;
          final ids = students.map((s) => s.id).toSet();
          final classes = students.map((s) => s.grade).toSet().length;

          return StreamBuilder<Map<String, String>>(
            stream: SchoolRecords.attendance(today),
            builder: (context, attendanceSnapshot) {
              if (attendanceSnapshot.hasError) {
                return _errorPage(
                  'Unable to load attendance: ${attendanceSnapshot.error}',
                );
              }

              if (!attendanceSnapshot.hasData) {
                return _loadingPage();
              }

              final attendance = attendanceSnapshot.data!;

              final marked = attendance.entries
                  .where(
                    (entry) =>
                        ids.contains(entry.key) && entry.value != 'unmarked',
                  )
                  .length;

              final present = attendance.entries
                  .where(
                    (entry) =>
                        ids.contains(entry.key) && entry.value == 'present',
                  )
                  .length;

              final percentage = marked == 0
                  ? null
                  : (present * 100 / marked).round();

              return StreamBuilder<List<SchoolInvoice>>(
                stream: SchoolFinance.invoices(month),
                builder: (context, invoiceSnapshot) {
                  if (invoiceSnapshot.hasError) {
                    return _errorPage(
                      'Unable to load fees: ${invoiceSnapshot.error}',
                    );
                  }

                  if (!invoiceSnapshot.hasData) {
                    return _loadingPage();
                  }

                  final invoices = invoiceSnapshot.data!
                      .where((invoice) => ids.contains(invoice.studentId))
                      .toList();

                  final collected = invoices.fold<int>(
                    0,
                    (sum, invoice) => sum + invoice.paid,
                  );

                  final outstanding = invoices
                      .where((invoice) => invoice.balance > 0)
                      .length;

                  return SchoolPage(
                    title: 'Overview',
                    child: PageContent(
                      title: 'Assalamu alaikum',
                      subtitle:
                          '${MaterialLocalizations.of(context).formatMediumDate(today)} · Campus overview',
                      children: [
                        Container(
                          padding: const EdgeInsets.all(19),
                          decoration: BoxDecoration(
                            color: SchoolColors.ink,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SCHOOL OVERVIEW',
                                style: TextStyle(
                                  color: SchoolColors.gold,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              SizedBox(height: 11),
                              Text(
                                'A good day to learn.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Your school at a glance, with the essentials close at hand.',
                                style: TextStyle(
                                  color: Color(0xFFD4DCE0),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        const SectionHeading('Today at school'),

                        Row(
                          children: [
                            Expanded(
                              child: MetricTile(
                                label: 'Enrolled',
                                value: '${students.length}',
                                note: 'Across $classes classes',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: MetricTile(
                                label: 'Present',
                                value: percentage == null
                                    ? '—'
                                    : '$percentage%',
                                note: '$present of $marked marked',
                                accent: SchoolColors.green,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        Row(
                          children: [
                            Expanded(
                              child: MetricTile(
                                label: 'Net fees paid',
                                value: SchoolFinance.pkr(collected),
                                note:
                                    'Invoices for ${SchoolFinance.monthLabel(today)}',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: MetricTile(
                                label: 'Needs attention',
                                value: '$outstanding',
                                note: 'Unpaid monthly invoices',
                                accent: SchoolColors.red,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 23),

                        const DashboardFundsSummary(),
                        const SizedBox(height: 23),

                        SectionHeading(
                          'Go to',
                          trailing: TextButton(
                            onPressed: () =>
                                Navigator.pushNamed(context, '/expenses'),
                            child: const Text('Expenses'),
                          ),
                        ),

                        _QuickLink(
                          icon: Icons.people_outline,
                          title: 'Student directory',
                          detail: 'Find a student or open their profile',
                          onTap: () =>
                              Navigator.pushNamed(context, '/students'),
                        ),

                        _QuickLink(
                          icon: Icons.fact_check_outlined,
                          title: 'Mark attendance',
                          detail: 'Record daily class attendance',
                          onTap: () =>
                              Navigator.pushNamed(context, '/attendance'),
                        ),

                        _QuickLink(
                          icon: Icons.receipt_long_outlined,
                          title: 'Fee collection',
                          detail: 'Review balances and record payments',
                          onTap: () => Navigator.pushNamed(context, '/fees'),
                        ),

                        _QuickLink(
                          icon: Icons.insights_outlined,
                          title: 'School reports',
                          detail: 'Attendance and finance summaries',
                          onTap: () => Navigator.pushNamed(context, '/reports'),
                        ),

                        _QuickLink(
                          icon: Icons.calendar_month_outlined,
                          title: 'Academic sessions',
                          detail: 'Manage academic years and session history',
                          onTap: () => Navigator.pushNamed(
                            context,
                            '/academic-sessions',
                          ),
                        ),
                        _QuickLink(
                          icon: Icons.trending_up_rounded,
                          title: 'Student promotion',
                          detail:
                              'Promote students and review academic history',
                          onTap: () => Navigator.pushNamed(
                            context,
                            '/student-promotion',
                          ),
                        ),
                        _QuickLink(
                          icon: Icons.class_outlined,
                          title: 'Class management',
                          detail: 'Create classes and sections',
                          onTap: () => Navigator.pushNamed(context, '/classes'),
                        ),
                        _QuickLink(
                          icon: Icons.badge_outlined,
                          title: 'Staff management',
                          detail: 'View and add staff records',
                          onTap: () => Navigator.pushNamed(context, '/staff'),
                        ),
                        _QuickLink(
                          icon: Icons.history_rounded,
                          title: 'Financial Audit Logs',
                          detail: 'Review financial transactions and changes',
                          onTap: () => Navigator.pushNamed(
                            context,
                            '/financial-audit-logs',
                          ),
                        ),
                        _QuickLink(
                          icon: Icons.account_balance_outlined,
                          title: 'Cash & Bank Accounts',
                          detail: 'Manage cash, banks and digital balances',
                          onTap: () => Navigator.pushNamed(
                            context,
                            '/financial-accounts',
                          ),
                        ),
                        _QuickLink(
                          icon: Icons.receipt_long_outlined,
                          title: 'Account Statements',
                          detail:
                              'Transaction history, transfers and PDF reports',
                          onTap: () =>
                              Navigator.pushNamed(context, '/fund-statements'),
                        ),

                        _QuickLink(
                          icon: Icons.warning_amber_outlined,
                          title: 'Fee defaulters',
                          detail: 'Review outstanding balances',
                          onTap: () =>
                              Navigator.pushNamed(context, '/defaulters'),
                        ),
                        const SizedBox(height: 17),

                        const Text(
                          'Figures are calculated from saved Local records. Fee totals relate to invoices for the current billing month.',
                          style: TextStyle(
                            color: SchoolColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _loadingPage() {
    return const SchoolPage(
      title: 'Overview',
      child: Center(child: CircularProgressIndicator()),
    );
  }

  Widget _errorPage(String message) {
    return SchoolPage(
      title: 'Overview',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: SchoolColors.line)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: SchoolColors.gold.withValues(alpha: .15),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, color: SchoolColors.blue, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: SchoolColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 12,
                      color: SchoolColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: SchoolColors.muted),
          ],
        ),
      ),
    );
  }
}
