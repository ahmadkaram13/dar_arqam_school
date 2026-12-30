import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login_screen.dart';
import 'design_foundation.dart';
import '../services/local_access.dart';
import '../services/school_access.dart';
import 'email_verification_screen.dart';
import 'student_dashboard_screen.dart';
import 'home_screen.dart';
import 'school_extensions_screen.dart';
import 'fees_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();

    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      data,
    ) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;

          Navigator.of(context)
              .pushNamedAndRemoveUntil('/update-password', (route) => false);
        });
      }
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  Future<String?> _getActiveRole(String userId) async {
    return LocalAccess.verify(userId);
  }

  String _accessMessage(Object? error) {
    if (error is StateError) return error.message;
    if (error is PostgrestException) {
      if (error.code == 'PGRST116') {
        return 'More than one active membership was returned. Ask your school administrator to check your account.';
      }
      return 'School membership lookup failed (${error.code ?? "database"}). Please retry.';
    }
    if (error is AuthException) return 'Please sign out and sign in again.';
    return 'Unable to verify school access (${error.runtimeType}). Check your connection and retry.';
  }

  Widget _screenForRole(String? role) {
    switch (role) {
      case 'owner':
      case 'admin':
        return const HomeScreen();

      case 'teacher':
        return const TeacherDashboardScreen();

      case 'accountant':
        return const FeesScreen();

      case 'parent':
      case 'student':
        return const StudentDashboardScreen();

      default:
        return const _MembershipBlocked(
          message:
              'No active school membership. Contact your school administrator.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      initialData: AuthState(
        AuthChangeEvent.initialSession,
        Supabase.instance.client.auth.currentSession,
      ),
      builder: (context, snapshot) {
        final session = Supabase.instance.client.auth.currentSession;

        if (session == null) {
          return const LoginScreen();
        }

        final user = session.user;

        if (user.emailConfirmedAt == null) {
          return const EmailVerificationScreen();
        }

        return FutureBuilder<String?>(
          key: ValueKey(user.id),
          future: _getActiveRole(user.id),
          builder: (context, roleSnapshot) {
            if (roleSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: SchoolProgress()));
            }

            if (roleSnapshot.hasError) {
              return _MembershipBlocked(
                message: _accessMessage(roleSnapshot.error),
                retry: () => setState(() {}),
              );
            }

            final role = roleSnapshot.data;

            if (role == null) {
              return _screenForRole(null);
            }

            final screen = _screenForRole(role);
            return SchoolRoleScope(
              role: role,
              child: screen is _MembershipBlocked
                  ? screen
                  : AccessEntrance(key: ValueKey(user.id), child: screen),
            );
          },
        );
      },
    );
  }
}

class ProtectedStudentScreen extends StatelessWidget {
  const ProtectedStudentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;
    final session = client.auth.currentSession;

    if (session == null) {
      return const LoginScreen();
    }

    if (session.user.emailConfirmedAt == null) {
      return const EmailVerificationScreen();
    }

    return FutureBuilder<String?>(
      future: client
          .from('school_memberships')
          .select('role')
          .eq('user_id', session.user.id)
          .eq('status', 'active')
          .maybeSingle()
          .then((membership) => membership?['role']?.toString()),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: SchoolProgress()));
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text('Unable to verify your school membership.'),
            ),
          );
        }

        if (snapshot.data == 'student' || snapshot.data == 'parent') {
          return const StudentDashboardScreen();
        }

        return const Scaffold(
          body: Center(
            child: Text('You do not have access to this dashboard.'),
          ),
        );
      },
    );
  }
}

class _MembershipBlocked extends StatelessWidget {
  const _MembershipBlocked({required this.message, this.retry});
  final String message;
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (retry != null)
              TextButton(onPressed: retry, child: const Text('Retry')),
            TextButton(
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
                }
              },
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    ),
  );
}
