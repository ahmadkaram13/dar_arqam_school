import 'campus_hub.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../models/auth_user_model.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() =>
      _StudentDashboardScreenState();
}

class _StudentDashboardScreenState
    extends State<StudentDashboardScreen> {
  final auth = Get.find<AuthController>();

  late Future<AuthUserModel?> profileFuture;
  bool isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    profileFuture = auth.getLocalUser();
  }

  Future<void> logout() async {
    setState(() => isLoggingOut = true);

    try {
      await auth.logout();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login',
            (route) => false,
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to complete logout. Try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoggingOut = false);
      }
    }
  }

  Widget profileRow(
      IconData icon,
      String label,
      String value,
      ) {
    return ListTile(
      leading: Icon(
        icon,
        color: const Color(0xFF123B72),
      ),
      title: Text(label),
      subtitle: Text(value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('Student Dashboard'),
        backgroundColor: const Color(0xFF123B72),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        actions: [
          const CampusBell(),
          IconButton(
            tooltip: 'Logout',
            onPressed: isLoggingOut ? null : logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: FutureBuilder<AuthUserModel?>(
        future: profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final profile = snapshot.data;
          final user = auth.currentUser;

          // Supabase user properties
          final name = profile?.fullName ??
              user?.userMetadata?['full_name']?.toString() ??
              'Student';

          final email =
              profile?.email ?? user?.email ?? '';

          final uid = profile?.uid ?? user?.id ?? '';

          final isVerified =
              user?.emailConfirmedAt != null;

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 550,
                ),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 45,
                      backgroundColor: Color(0xFF123B72),
                      child: Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 50,
                      ),
                    ),

                    const SizedBox(height: 16),

                    Text(
                      'Welcome, $name',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF123B72),
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Dar-e-Arqam School Management System',
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 24),

                    Card(
                      elevation: 3,
                      child: Column(
                        children: [
                          profileRow(
                            Icons.person,
                            'Full Name',
                            name,
                          ),

                          const Divider(),

                          profileRow(
                            Icons.email,
                            'Email Address',
                            email,
                          ),

                          const Divider(),

                          profileRow(
                            Icons.badge,
                            'Supabase User ID',
                            uid,
                          ),

                          const Divider(),

                          profileRow(
                            Icons.verified_user,
                            'Email Status',
                            isVerified
                                ? 'Verified'
                                : 'Not verified',
                          ),

                          const Divider(),

                          profileRow(
                            Icons.storage,
                            'Local Storage',
                            profile != null
                                ? 'Profile loaded locally'
                                : 'Local profile unavailable',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor:
                          const Color(0xFF123B72),
                        ),
                        onPressed:
                        isLoggingOut ? null : logout,
                        icon: const Icon(Icons.logout),
                        label: Text(
                          isLoggingOut
                              ? 'Logging out...'
                              : 'LOGOUT',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
