import '../services/school_access.dart';
import '../services/supabase_service.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/academic_session_controller.dart';
import 'design_foundation.dart';
import 'dashboard_funds_summary.dart';

import 'package:material_ui/material_ui.dart';

import 'school_shell.dart';
import 'school_theme.dart';
import 'school_records.dart';
import 'school_finance.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _finance = false;

  @override
  Widget build(BuildContext context) {
    final name = Get.isRegistered<AuthController>()
        ? (Get.find<AuthController>().currentUser?.userMetadata?['full_name']
              ?.toString()
              .trim())
        : null;
    final session = Get.isRegistered<AcademicSessionController>()
        ? (Get.find<AcademicSessionController>().activeSession?['name']
              ?.toString())
        : null;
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
          return SchoolPage(
            title: _finance ? 'Finance' : 'Overview',
            child: PageContent(
              title: name == null || name.isEmpty
                  ? 'Assalamu alaikum'
                  : 'Assalamu alaikum, $name',
              subtitle:
                  '${MaterialLocalizations.of(context).formatMediumDate(today)} · ${_finance ? 'Financial overview' : (session ?? 'Campus overview')}',
              children: [
                LayoutBuilder(builder: (context, box) {
                  final colors = Theme.of(context).colorScheme;
                  return PopupMenuButton<bool>(
                    tooltip: 'Switch dashboard',
                    position: PopupMenuPosition.under,
                    offset: const Offset(0, 6),
                    constraints: BoxConstraints.tightFor(width: box.maxWidth),
                    color: colors.surface,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: colors.outlineVariant),
                    ),
                    onSelected: (value) {
                      if (value != _finance) setState(() => _finance = value);
                    },
                    itemBuilder: (_) => [
                      for (final finance in [false, true])
                        PopupMenuItem<bool>(
                          value: finance,
                          child: Row(children: [
                            Icon(finance ? Icons.account_balance_wallet_outlined
                                : Icons.dashboard_outlined, color: colors.primary),
                            const SizedBox(width: 12),
                            Expanded(child: Text(finance ? 'Finance' : 'Overview')),
                            if (_finance == finance)
                              Icon(Icons.check_rounded, color: colors.primary),
                          ]),
                        ),
                    ],
                    child: InputDecorator(
                      isEmpty: false,
                      decoration: InputDecoration(
                        labelText: 'Dashboard',
                        prefixIcon: Icon(_finance ? Icons.account_balance_wallet_outlined
                            : Icons.dashboard_outlined),
                        suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      child: Text(_finance ? 'Finance' : 'Overview',
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                  );
                }),
                const SizedBox(height: 20),
                if (!_finance) ...[
                  if (SchoolAccess.adminRoles.contains(SchoolRoleScope.roleOf(context)))
                    _SchoolSetup(hasStudents: students.isNotEmpty),
                  SchoolEntrance(
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF102B50), Color(0xFF185ABD)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'DAR-E-ARQAM SCHOOL',
                                  style: TextStyle(
                                    color: SchoolColors.gold,
                                    letterSpacing: 1.4,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                Text(
                                  '${students.length} students',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Across $classes classes',
                                  style: const TextStyle(
                                    color: Color(0xFFDEECFF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.school_rounded,
                            size: 52,
                            color: SchoolColors.gold,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  const SchoolEntrance(
                    delay: 90,
                    child: SectionHeading('Today at school'),
                  ),

                  StreamBuilder<Map<String, String>>(
                    stream: SchoolRecords.attendance(today),
                    builder: (context, attendanceSnapshot) {
                      if (attendanceSnapshot.hasError) {
                        return const SchoolNotice('Unable to load attendance.', error: true);
                      }
                      if (!attendanceSnapshot.hasData) {
                        return const SchoolProgress.line();
                      }
                      final records = attendanceSnapshot.data!;
                      final counts = <String, int>{};
                      for (final id in ids) {
                        final status = records[id] ?? 'unmarked';
                        counts[status] = (counts[status] ?? 0) + 1;
                      }
                      final marked = ids.length - (counts['unmarked'] ?? 0);
                      final present = counts['present'] ?? 0;
                      final other = marked - present - (counts['late'] ?? 0)
                          - (counts['absent'] ?? 0) - (counts['leave'] ?? 0);
                      return _Breakdown(
                        key: const ValueKey('attendance'),
                        title: 'Attendance',
                        icon: Icons.fact_check_outlined,
                        summary: marked == 0
                            ? 'No attendance marked yet'
                            : '$marked of ${ids.length} marked · ${(100 * present / marked).round()}% present among marked',
                        parts: {
                          'Present': present,
                          'Late': counts['late'] ?? 0,
                          'Absent': counts['absent'] ?? 0,
                          'On leave': counts['leave'] ?? 0,
                          if (other > 0) 'Other': other,
                          'Unmarked': ids.length - marked,
                        },
                      );
                    },
                  ),
                ] else ...[
                  StreamBuilder<List<SchoolInvoice>>(
                    stream: SchoolFinance.invoices(month),
                    builder: (context, invoiceSnapshot) {
                      if (invoiceSnapshot.hasError) {
                        return const SchoolNotice('Unable to load fees.', error: true);
                      }
                      if (!invoiceSnapshot.hasData) {
                        return const SchoolProgress.line();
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
                      final remaining = invoices.fold<int>(
                        0, (sum, invoice) => sum + (invoice.balance > 0 ? invoice.balance : 0),
                      );
                      return _Breakdown(
                        key: const ValueKey('fees'),
                        title: 'Fees · ${SchoolFinance.monthLabel(today)}',
                        icon: Icons.receipt_long_outlined,
                        summary: invoices.isEmpty
                            ? 'No invoices for this month'
                            : '$outstanding of ${invoices.length} invoices have a balance',
                        money: true,
                        parts: {'Net fees paid': collected, 'Outstanding': remaining},
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const DashboardFundsSummary(),
                ],
                const SizedBox(height: 23),
                SectionHeading(
                  'Go to',
                  trailing: TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, '/expenses'),
                    child: const Text('Expenses'),
                  ),
                ),


                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  child: Text('People & attendance', style: Theme.of(context).textTheme.titleSmall),
                ),
                SchoolLinkGrid(
                  children: [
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
                      icon: Icons.badge_outlined,
                      title: 'Staff management',
                      detail: 'View and add staff records',
                      onTap: () =>
                          Navigator.pushNamed(context, '/staff'),
                    ),
                  ],
                ),

                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  child: Text('Academics & reports', style: Theme.of(context).textTheme.titleSmall),
                ),
                SchoolLinkGrid(
                  children: [
                    _QuickLink(
                      icon: Icons.class_outlined,
                      title: 'Class management',
                      detail: 'Create classes and sections',
                      onTap: () =>
                          Navigator.pushNamed(context, '/classes'),
                    ),
                    _QuickLink(
                      icon: Icons.calendar_month_outlined,
                      title: 'Academic sessions',
                      detail:
                          'Manage academic years and session history',
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/academic-sessions',
                      ),
                    ),
                    _QuickLink(
                      icon: Icons.trending_up_rounded,
                      title: 'Student promotion',
                      detail: 'Promote students and review academic history',
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/student-promotion',
                      ),
                    ),
                    _QuickLink(
                      icon: Icons.insights_outlined,
                      title: 'School reports',
                      detail: 'Attendance and finance summaries',
                      onTap: () =>
                          Navigator.pushNamed(context, '/reports'),
                    ),
                  ],
                ),

                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  child: Text('Finance', style: Theme.of(context).textTheme.titleSmall),
                ),
                SchoolLinkGrid(
                  children: [
                    _QuickLink(
                      icon: Icons.receipt_long_outlined,
                      title: 'Fee collection',
                      detail: 'Review balances and record payments',
                      onTap: () =>
                          Navigator.pushNamed(context, '/fees'),
                    ),
                    _QuickLink(
                      icon: Icons.warning_amber_outlined,
                      title: 'Fee defaulters',
                      detail: 'Review outstanding balances',
                      onTap: () =>
                          Navigator.pushNamed(context, '/defaulters'),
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
                      detail: 'Transaction history, transfers and PDF reports',
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/fund-statements',
                      ),
                    ),
                    _QuickLink(
                      icon: Icons.history_rounded,
                      title: 'Financial Audit Logs',
                      detail:
                          'Review financial transactions and changes',
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/financial-audit-logs',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),

                Text(
                  _finance
                      ? 'Fee totals relate to invoices for the current billing month.'
                      : 'Figures are calculated from saved local records.',
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _loadingPage() {
    return const SchoolPage(title: 'Overview', child: SchoolSkeleton());
  }

  Widget _errorPage(String message) {
    return SchoolPage(
      title: 'Overview',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: SchoolNotice(message, error: true),
          ),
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
    return SchoolActionCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _Breakdown extends StatefulWidget {
  const _Breakdown({
    super.key,
    required this.title,
    required this.icon,
    required this.summary,
    required this.parts,
    this.money = false,
  });

  final String title;
  final IconData icon;
  final String summary;
  final Map<String, int> parts;
  final bool money;

  @override
  State<_Breakdown> createState() => _BreakdownState();
}

class _BreakdownState extends State<_Breakdown> {
  String? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final parts = widget.parts;
    final label = parts.containsKey(selected) ? selected! : parts.keys.first;
    final total = parts.values.fold<int>(0, (a, b) => a + b);
    final value = parts[label]!;
    final ratio = total > 0 ? (value / total).clamp(0.0, 1.0).toDouble() : 0.0;
    final percent = total == 0 ? '—' : '${(100 * ratio).round()}%';
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320);
    String format(int n) => widget.money ? SchoolFinance.pkr(n) : '$n';
    final ring = Semantics(
      label: '$label, $percent',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 94,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: ratio),
                curve: Curves.easeOutCubic,
                duration: duration,
                builder: (_, progress, child) => CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 9,
                  strokeCap: StrokeCap.round,
                  backgroundColor: const Color(0xFF355888),
                  color: SchoolColors.gold,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(percent, style: const TextStyle(
                  color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800,
                )),
              ),
            ),
          ],
        ),
      ),
    );
    final description = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(
          color: SchoolColors.gold, fontWeight: FontWeight.w700,
        )),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: duration,
          child: Text(
            format(value),
            key: ValueKey((label, value)),
            style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 26,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.money ? 'of ${format(total)} billed' : 'of $total enrolled',
          style: const TextStyle(color: Color(0xFFD7E8FF)),
        ),
      ],
    );
    return SchoolEntrance(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: colors.surface,
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(21),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF102B50),
                    dark ? const Color(0xFF143865) : const Color(0xFF164C9A),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(widget.icon, color: SchoolColors.gold),
                    const SizedBox(width: 10),
                    Expanded(child: Text(widget.title, style: const TextStyle(
                      color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700,
                    ))),
                  ]),
                  const SizedBox(height: 23),
                  LayoutBuilder(builder: (context, box) {
                    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                    if (box.maxWidth < (widget.money ? 350 : 250) * scale) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Center(child: ring), const SizedBox(height: 20), description],
                      );
                    }
                    return Row(children: [
                      Expanded(child: description), const SizedBox(width: 20), ring,
                    ]);
                  }),
                  const SizedBox(height: 20),
                  Text(widget.summary, style: const TextStyle(color: Colors.white)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final entry in parts.entries)
                    ChoiceChip(
                      label: Text('${entry.key} · ${format(entry.value)}',
                          softWrap: true),
                      selected: label == entry.key,
                      showCheckmark: false,
                      selectedColor: SchoolColors.gold,
                      labelStyle: TextStyle(
                        color: label == entry.key ? const Color(0xFF102B50) : colors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => selected = entry.key),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SchoolSetup extends StatefulWidget {
  const _SchoolSetup({required this.hasStudents});
  final bool hasStudents;

  @override
  State<_SchoolSetup> createState() => _SchoolSetupState();
}

class _SchoolSetupState extends State<_SchoolSetup> {
  static const steps = [
    ('Activate an academic session', '/academic-sessions'),
    ('Create a class', '/classes'),
    ('Add a staff member', '/staff'),
    ('Register a student', '/students'),
  ];

  late Future<List<bool>> checks = _load();

  Future<List<bool>> _load() async {
    final school = await Get.find<AuthController>().getActiveSchoolId();
    Future<bool> exists(String table) async {
      final query = SupabaseService.client.from(table)
          .select('school_id').eq('school_id', school);
      if (table == 'academic_sessions') {
        final rows = await query.eq('is_active', true).limit(1);
        return rows.isNotEmpty;
      }
      final rows = await query.limit(1);
      return rows.isNotEmpty;
    }

    return Future.wait([
      exists('academic_sessions'),
      exists('classes'),
      exists('staff_directory'),
    ]);
  }

  void _refresh() => setState(() => checks = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<bool>>(
      future: checks,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError) {
          return ListTile(
            title: const Text('Could not check school setup'),
            trailing: IconButton(
              tooltip: 'Retry setup check',
              icon: const Icon(Icons.refresh),
              onPressed: _refresh,
            ),
          );
        }
        final done = [...snapshot.data!, widget.hasStudents];
        final count = done.where((v) => v).length;
        if (count == steps.length) return const SizedBox.shrink();
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Card(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text('School setup', style: theme.textTheme.titleMedium),
                  subtitle: Text('$count of ${steps.length} complete'),
                  trailing: IconButton(
                    tooltip: 'Refresh setup',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: LinearProgressIndicator(value: count / steps.length),
                ),
                for (var i = 0; i < steps.length; i++)
                  if (!done[i])
                    ListTile(
                      title: Text(steps[i].$1),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.pushNamed(context, steps[i].$2);
                        if (mounted) _refresh();
                      },
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}
