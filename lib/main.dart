import 'screens/design_foundation.dart';
import 'screens/school_extensions_screen.dart';
import 'screens/fund_statement_screen.dart';
import 'screens/account_reconciliation_screen.dart';
import 'screens/financial_accounts_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:get/get.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services/local_access.dart';
import 'services/school_access.dart';
import 'screens/expenses_screen.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/update_password_screen.dart';
import 'services/supabase_service.dart';
import 'controllers/auth_controller.dart';

// Authentication screens
import 'screens/auth_gate.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/email_verification_screen.dart';
// Existing school management screens
import 'screens/school_theme.dart';
import 'screens/home_screen.dart';
import 'screens/student_management_screen.dart';
import 'screens/attendance_screen.dart';
import 'screens/fees_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/cash_receipts_screen.dart';
import 'screens/defaulter_list_screen.dart';
import 'screens/staff_management_screen.dart';
import 'screens/class_management_screen.dart';
import 'screens/student_promotion_screen.dart';
import 'screens/academic_sessions_screen.dart';
import 'screens/financial_audit_logs_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!SupabaseService.hasConfiguration) {
    runApp(
      const _StartupErrorApp(
        message:
            'Supabase configuration is missing. Run the app with '
            'SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY dart-defines.',
      ),
    );
    return;
  }

  try {
    // Initialize existing Hive database.
    await Hive.initFlutter();
    try {
      await restoreSchoolMode();
    } catch (_) {
      debugPrint('Appearance storage unavailable. Using system theme.');
    }

    await Hive.openBox('local_students');
    await Hive.openBox('local_attendance');
    await Hive.openBox('local_fees');
    await Hive.openBox('local_invoices');
    await Hive.openBox('local_payments');
    await Hive.openBox('local_reversals');
    await Hive.openBox('local_sync_queue');

    await Hive.openBox('local_operations');
    await Hive.openBox('local_data_ownership');

    // Initialize Supabase.
    await SupabaseService.initialize();

    // Initialize GetX authentication controller.
    Get.put(AuthController(), permanent: true);

    runApp(const ProviderScope(child: DarArqamApp()));
  } catch (error) {
    debugPrint('App initialization failed: ${error.runtimeType}');
    runApp(
      const _StartupErrorApp(
        message:
            'Unable to initialize the app. Check the Supabase configuration, '
            'internet connection and local storage, then restart the app.',
      ),
    );
  }
}

class _StartupErrorApp extends StatelessWidget {
  final String message;
  const _StartupErrorApp({required this.message});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: schoolTheme,
    home: Scaffold(
      appBar: AppBar(title: const Text('Dar-e-Arqam School')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    ),
  );
}

class DarArqamApp extends StatelessWidget {
  final Widget? homeOverride;

  const DarArqamApp({super.key, this.homeOverride});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: schoolMode,
      builder: (context, mode, _) => MaterialApp(
        themeMode: mode,
        darkTheme: schoolDarkTheme,
        themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        debugShowCheckedModeBanner: false,
        title: 'Dar-e-Arqam School Management System',
        theme: schoolTheme,
        initialRoute: '/',
        routes: {
          // Authentication routes
          '/': (context) =>
              homeOverride ?? const SplashScreen(destination: AuthGate()),

          '/update-password': (context) => const UpdatePasswordScreen(),

          '/login': (context) => const LoginScreen(),

          '/register': (context) => const RegisterScreen(),

          '/forgot-password': (context) => const ForgotPasswordScreen(),

          '/verify-email': (context) => const EmailVerificationScreen(),

          '/student-dashboard': (context) => const ProtectedStudentScreen(),
          '/teacher-dashboard': (context) => const RoleGuard(
            allowedRoles: {'teacher'},
            child: TeacherDashboardScreen(),
          ),

          // Owner and Admin
          '/home': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.adminRoles,
            child: HomeScreen(),
          ),

          '/financial-audit-logs': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.adminRoles,
            child: FinancialAuditLogsScreen(),
          ),
          '/academic-sessions': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.adminRoles,
            child: AcademicSessionsScreen(),
          ),
          '/student-promotion': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.adminRoles,
            child: StudentPromotionScreen(),
          ),
          '/classes': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.adminRoles,
            child: ClassManagementScreen(),
          ),

          '/staff': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.adminRoles,
            child: StaffManagementScreen(),
          ),

          // Students
          '/students': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.studentRecordRoles,
            child: StudentManagementScreen(),
          ),

          // Attendance
          '/attendance': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.studentRecordRoles,
            child: AttendanceScreen(),
          ),

          // Fees and accounts
          '/fees': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: FeesScreen(),
          ),

          '/cash-receipts': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: CashReceiptsScreen(),
          ),

          '/defaulters': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: DefaulterListScreen(),
          ),

          '/financial-accounts': (context) => RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: FinancialAccountsScreen(),
          ),

          '/account-reconciliation': (context) => RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: AccountReconciliationScreen(),
          ),

          '/fund-statements': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: FundStatementScreen(),
          ),

          '/expenses': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: ExpensesScreen(),
          ),

          '/add-expense': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: ExpensesScreen(),
          ),

          '/reports': (context) => const RoleGuard(
            allowedRoles: SchoolAccess.financeRoles,
            child: ReportsScreen(),
          ),
        },
      ),
    );
  }
}

// Role-based route protection.
class RoleGuard extends StatefulWidget {
  final Widget child;
  final Set<String> allowedRoles;

  const RoleGuard({super.key, required this.child, required this.allowedRoles});

  @override
  State<RoleGuard> createState() => _RoleGuardState();
}

class _RoleGuardState extends State<RoleGuard> {
  String? _loadedUserId;
  Future<String?>? _roleFuture;

  Future<String?> _getActiveRole(String userId) async {
    return LocalAccess.verify(userId);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      initialData: AuthState(
        AuthChangeEvent.initialSession,
        Supabase.instance.client.auth.currentSession,
      ),
      builder: (context, authSnapshot) {
        final session = Supabase.instance.client.auth.currentSession;

        if (session == null) {
          _loadedUserId = null;
          _roleFuture = null;
          return const LoginScreen();
        }

        if (session.user.emailConfirmedAt == null) {
          return const EmailVerificationScreen();
        }

        final userId = session.user.id;

        if (_loadedUserId != userId || _roleFuture == null) {
          _loadedUserId = userId;
          _roleFuture = _getActiveRole(userId);
        }

        return FutureBuilder<String?>(
          future: _roleFuture,
          builder: (context, roleSnapshot) {
            if (roleSnapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (roleSnapshot.hasError) {
              return const Scaffold(
                body: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Unable to verify your school permissions. '
                      'Please check your internet connection.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }

            final role = roleSnapshot.data;

            if (role == null) {
              return const Scaffold(
                body: Center(
                  child: Text(
                    'No active school membership found. '
                    'Please contact your administrator.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (widget.allowedRoles.contains(role)) {
              return SchoolRoleScope(role: role, child: widget.child);
            }

            return const Scaffold(
              body: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Access denied. You do not have permission '
                    'to open this screen.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
