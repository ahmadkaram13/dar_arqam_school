
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState
    extends State<EmailVerificationScreen> {
  final auth = Get.find<AuthController>();

  bool isLoading = false;

  String get verificationEmail {
    return auth.currentUser?.email ?? auth.pendingEmail.value;
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> verifyEmail() async {
    setState(() => isLoading = true);

    try {
      final verified = await auth.checkEmailVerification();

      if (!mounted) return;

      if (verified) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/student-dashboard',
              (route) => false,
        );
      } else {
        showMessage(
          auth.errorMessage.value.isNotEmpty
              ? auth.errorMessage.value
              : 'Email is not verified yet. Open the verification link first.',
        );
      }
    } catch (_) {
      if (mounted) {
        showMessage('Unable to check verification.');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> resendEmail() async {
    setState(() => isLoading = true);

    try {
      final success = await auth.resendVerification();

      if (!mounted) return;

      showMessage(
        success
            ? 'Verification email sent successfully.'
            : auth.errorMessage.value,
      );
    } catch (_) {
      if (mounted) {
        showMessage('Unable to resend email.');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> logout() async {
    setState(() => isLoading = true);

    try {
      await auth.logout();
      auth.pendingEmail.value = '';

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login',
            (route) => false,
      );
    } catch (_) {
      if (mounted) {
        showMessage('Logout failed. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('Email Verification'),
        backgroundColor: const Color(0xFF123B72),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.mark_email_unread,
                      size: 85,
                      color: Color(0xFF123B72),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Verify Your Email',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF123B72),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'A verification link has been sent '
                          'to your email address.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Obx(
                          () => Text(
                        verificationEmail,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Open your email inbox, click the '
                          'verification link, and return here.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: const Color(0xFF123B72),
                        ),
                        onPressed: isLoading ? null : verifyEmail,
                        child: isLoading
                            ? const CircularProgressIndicator()
                            : const Text('I HAVE VERIFIED MY EMAIL'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: isLoading ? null : resendEmail,
                      child: const Text('Resend Verification Email'),
                    ),
                    TextButton(
                      onPressed: isLoading ? null : logout,
                      child: const Text('Back to Login'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
