import 'design_foundation.dart';
import 'campus_hub.dart';
import 'school_extensions_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import 'school_finance.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final auth = Get.find<AuthController>();

  late Future<Map<String, dynamic>> records;
  bool isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    records = fetch();
  }

  Future<Map<String, dynamic>> fetch() async {
    final user = auth.currentUser?.id;
    if (user == null) throw StateError('Sign in required');
    final result = await SupabaseService.client.rpc(
      'school_results_v1',
      params: {'p_action': 'view', 'p_data': <String, dynamic>{}},
    );
    if (user != auth.currentUser?.id ||
        !const {'student', 'parent'}.contains(result['role'])) {
      throw StateError('Session changed');
    }
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> refresh() async {
    setState(() => records = fetch());
    try {
      await records;
    } catch (_) {
      // FutureBuilder displays the retry action.
    }
  }

  Future<void> logout() async {
    setState(() => isLoggingOut = true);

    try {
      await auth.logout();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to complete logout. Try again.')),
      );
    } finally {
      if (mounted) {
        setState(() => isLoggingOut = false);
      }
    }
  }

  Widget summary(Map student, List exams) {
    final attendance = student['attendance'] as Map? ?? {};
    final papers = exams
        .where((e) => (e['scores'] as Map?)?.containsKey(student['id']) == true)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              colors: [Color(0xff102b50), Color(0xff185abd)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DAR-E-ARQAM SCHOOL',
                style: TextStyle(
                  color: Color(0xffffce37),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${student["name"]}',
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Text(
                'Admission # ${student["admission"]}',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Attendance this month',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 28,
                  runSpacing: 12,
                  children: [
                    for (final label in ['Present', 'Absent', 'Leave'])
                      Column(
                        children: [
                          Text(
                            '${attendance[label.toLowerCase()] ?? 0}',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(label),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: Text(
              student['balance'] is num
                  ? SchoolFinance.pkr(student['balance'] as num)
                  : 'Unavailable',
            ),
            subtitle: const Text('Outstanding fees through this month'),
          ),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: const Text('Published results'),
                subtitle: papers.isEmpty
                    ? const Text('No published results yet')
                    : null,
              ),
              for (final e in papers)
                ListTile(
                  title: Text('${e["subject"]} · ${e["title"]}'),
                  subtitle: Text('${e["day"]}'),
                  trailing: Text(
                    '${e["scores"][student["id"]] ?? "—"} / ${e["maximum"]}',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const FittedBox(fit: BoxFit.scaleDown, child: Text('Dashboard')),
      automaticallyImplyLeading: false,
      actions: [
        IconButton(
          tooltip: 'School modules',
          icon: const Icon(Icons.apps_rounded),
          onPressed: () => openSchoolExtensions(context),
        ),
        const AppearanceMenu(),
        const CampusBell(),
        IconButton(
          tooltip: 'Sign out',
          onPressed: isLoggingOut ? null : logout,
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => openSchoolHub(context),
                      icon: const Icon(Icons.campaign_outlined),
                      label: const Text('Notices'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => openSchoolHub(context, timetable: true),
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: const Text('Timetable'),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: refresh,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FutureBuilder<Map<String, dynamic>>(
                  future: records,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const LinearProgressIndicator();
                    }
                    if (snap.hasError) {
                      return ListTile(
                        title: const Text('Could not load school records.'),
                        trailing: TextButton(
                          onPressed: refresh,
                          child: const Text('Retry'),
                        ),
                      );
                    }
                    final students = snap.data?['students'] as List? ?? [];
                    final exams = snap.data?['exams'] as List? ?? [];
                    if (students.isEmpty) {
                      return const Text(
                        'Ask the school office to link your student record.',
                      );
                    }
                    return Column(
                      children: [
                        for (final s in students) summary(s as Map, exams),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
